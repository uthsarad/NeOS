use std::collections::HashSet;
use std::env;
use std::fs::{self, File};
use std::io::{BufRead, BufReader};
use std::path::{Path, PathBuf};
use std::process::ExitCode;

// NeOS ships x86_64 only (profiledef.sh arch="x86_64"); Arch dropped i686 in
// 2017 and no aarch64 port exists, so only the built architecture is audited.
const PACKAGE_FILES: [&str; 1] = ["packages.x86_64"];
const REQUIRED_PROFILE_FILES: [&str; 6] = [
    "profiledef.sh",
    "pacman.conf",
    "grub/grub.cfg",
    "syslinux/syslinux.cfg",
    "airootfs/etc/pacman.d/neos-mirrorlist",
    "airootfs/etc/pacman.d/chaotic-mirrorlist",
];
const CALAMARES_SETTINGS: &str = "airootfs/etc/calamares/settings.conf";
const CALAMARES_MODULES_DIR: &str = "airootfs/etc/calamares/modules";
const REQUIRED_PACKAGES: [&str; 6] = [
    "base",
    "mkinitcpio",
    "mkinitcpio-archiso",
    "networkmanager",
    "sudo",
    "vim",
];

fn main() -> ExitCode {
    let root = match parse_root_arg(env::args().skip(1)) {
        Ok(path) => path,
        Err(err) => {
            eprintln!("[FAIL] NeOS profile audit argument error: {err}");
            return ExitCode::from(2);
        }
    };

    match run_audit(&root) {
        Ok(summary) => {
            println!("[PASS] NeOS profile audit passed");
            println!("{summary}");
            ExitCode::SUCCESS
        }
        Err(err) => {
            eprintln!("[FAIL] NeOS profile audit failed: {err}");
            ExitCode::from(1)
        }
    }
}

fn parse_root_arg<I>(mut args: I) -> Result<PathBuf, String>
where
    I: Iterator<Item = String>,
{
    let mut root = PathBuf::from(".");

    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--root" => {
                let value = args
                    .next()
                    .ok_or_else(|| "--root requires a directory path".to_string())?;
                if value.trim().is_empty() {
                    return Err("--root path must not be empty".to_string());
                }
                root = PathBuf::from(value);
            }
            "-h" | "--help" => {
                println!("Usage: neos-profile-audit [--root <profile-dir>]");
                std::process::exit(0);
            }
            other => {
                return Err(format!(
                    "unknown argument '{other}' (expected: --root <profile-dir>)"
                ));
            }
        }
    }

    Ok(root)
}

fn run_audit(root: &Path) -> Result<String, String> {
    assert_required_files(root)?;
    assert_mirrorlists_have_servers(root)?;
    assert_profiledef_properties(root)?;
    assert_file_permissions_targets(root)?;
    assert_calamares_module_configs(root)?;

    let mut parsed_files: Vec<(String, HashSet<String>)> = Vec::new();
    for relative in PACKAGE_FILES {
        let path = root.join(relative);
        let packages = parse_package_file(&path)?;
        parsed_files.push((relative.to_string(), packages));
    }

    assert_required_packages(&parsed_files)?;
    assert_arch_specific_expectations(&parsed_files)?;

    Ok(build_summary(&parsed_files))
}

/// Ensures every path listed in `file_permissions=(...)` in `profiledef.sh` has
/// a valid `uid:gid:mode` spec and actually exists inside `airootfs/` (unless
/// it is `/root` or generated at chroot runtime). Missing paths abort `mkarchiso`.
fn assert_file_permissions_targets(root: &Path) -> Result<(), String> {
    let path = root.join("profiledef.sh");
    let content = fs::read_to_string(&path)
        .map_err(|err| format!("unable to read {}: {err}", path.display()))?;
    let airootfs = root.join("airootfs");

    let mut in_perms = false;
    for (lineno, raw_line) in content.lines().enumerate() {
        let trimmed = strip_inline_comment(raw_line).trim();
        if !in_perms {
            if trimmed.starts_with("file_permissions=(") {
                in_perms = !trimmed.contains(')');
            }
            continue;
        }
        if trimmed.starts_with(')') {
            break;
        }
        if trimmed.is_empty() {
            continue;
        }
        // Expect `["/path"]="uid:gid:mode"`
        let Some(rest) = trimmed.strip_prefix("[\"") else {
            continue;
        };
        let Some((rel_target, spec_part)) = rest.split_once("\"]=") else {
            return Err(format!(
                "{}:{} malformed file_permissions entry: {trimmed}",
                path.display(),
                lineno + 1
            ));
        };
        if !rel_target.starts_with('/') || rel_target.contains("..") {
            return Err(format!(
                "{}:{} unsafe file_permissions target '{rel_target}'",
                path.display(),
                lineno + 1
            ));
        }
        let spec = spec_part.trim().trim_matches('"');
        let parts: Vec<&str> = spec.split(':').collect();
        if parts.len() != 3
            || parts[0].parse::<u32>().is_err()
            || parts[1].parse::<u32>().is_err()
            || u32::from_str_radix(parts[2], 8).is_err()
        {
            return Err(format!(
                "{}:{} invalid uid:gid:mode '{spec}' for '{rel_target}'",
                path.display(),
                lineno + 1
            ));
        }
        if airootfs.is_dir() && rel_target != "/root" {
            let expected = airootfs.join(rel_target.trim_start_matches('/'));
            if !expected.exists() && expected.symlink_metadata().is_err() {
                return Err(format!(
                    "{}:{} file_permissions target '{}' does not exist at {}",
                    path.display(),
                    lineno + 1,
                    rel_target,
                    expected.display()
                ));
            }
        }
    }
    Ok(())
}

/// Ensures every local Calamares module configuration named by settings.conf is
/// shipped in the profile. This catches installer configuration drift before an
/// ISO is built, where Calamares would otherwise fail only at install time.
fn assert_calamares_module_configs(root: &Path) -> Result<(), String> {
    let settings_path = root.join(CALAMARES_SETTINGS);
    let content = fs::read_to_string(&settings_path)
        .map_err(|err| format!("unable to read {}: {err}", settings_path.display()))?;

    for (line_number, raw_line) in content.lines().enumerate() {
        let without_comment = strip_inline_comment(raw_line);
        let trimmed = without_comment.trim();
        let Some(value) = trimmed.strip_prefix("config:") else {
            continue;
        };

        let config = value.trim().trim_matches(|c| c == '\"' || c == '\'');
        if config.is_empty() {
            return Err(format!(
                "{}:{} declares an empty Calamares module config",
                settings_path.display(),
                line_number + 1
            ));
        }

        let config_path = Path::new(config);
        if config_path.is_absolute()
            || config_path.components().count() != 1
            || config_path.file_name().is_none()
        {
            return Err(format!(
                "{}:{} declares unsafe Calamares module config '{}'; expected a file name within {}",
                settings_path.display(),
                line_number + 1,
                config,
                root.join(CALAMARES_MODULES_DIR).display()
            ));
        }

        let expected_path = root.join(CALAMARES_MODULES_DIR).join(config_path);
        if !expected_path.is_file() {
            return Err(format!(
                "{}:{} declares Calamares module config '{}', but expected file is missing: {}",
                settings_path.display(),
                line_number + 1,
                config,
                expected_path.display()
            ));
        }
    }

    Ok(())
}

fn assert_profiledef_properties(root: &Path) -> Result<(), String> {
    let path = root.join("profiledef.sh");
    let content = fs::read_to_string(&path)
        .map_err(|err| format!("unable to read {}: {err}", path.display()))?;

    let valid_bootmodes = [
        "uefi.grub",
        "uefi.systemd-boot",
        "bios.syslinux",
        "bios.syslinux.mbr",
        "bios.syslinux.eltorito",
        "uefi-ia32.grub.esp",
        "uefi-x64.grub.esp",
        "uefi-x64.grub.eltorito",
    ];

    let mut pacman_conf_val = None;
    let mut bootmodes_val = None;
    let mut in_bootmodes = false;
    let mut bootmodes_acc = String::new();

    // Extract values, taking the last definition in case of duplicates and
    // supporting both single-line and multi-line bootmodes=(...) arrays with
    // trailing `#` comments stripped outside quotes.
    for raw_line in content.lines() {
        let code_line = strip_inline_comment(raw_line);
        let trimmed = code_line.trim();
        if in_bootmodes {
            if let Some(end_idx) = trimmed.find(')') {
                bootmodes_acc.push(' ');
                bootmodes_acc.push_str(&trimmed[..end_idx]);
                bootmodes_val = Some(bootmodes_acc.trim().to_string());
                bootmodes_acc.clear();
                in_bootmodes = false;
            } else {
                bootmodes_acc.push(' ');
                bootmodes_acc.push_str(trimmed);
            }
            continue;
        }
        if let Some(stripped) = trimmed.strip_prefix("pacman_conf=") {
            pacman_conf_val = Some(stripped.trim_matches(|c| c == '"' || c == '\'').to_string());
        } else if let Some(stripped) = trimmed.strip_prefix("bootmodes=(") {
            if let Some(end_idx) = stripped.find(')') {
                bootmodes_val = Some(stripped[..end_idx].to_string());
            } else {
                bootmodes_acc.clear();
                bootmodes_acc.push_str(stripped);
                in_bootmodes = true;
            }
        }
    }

    if let Some(val) = pacman_conf_val {
        if val.is_empty() {
            return Err("pacman_conf is set to an empty string in profiledef.sh.\n\nHow to fix:\n  - Open 'profiledef.sh'\n  - Provide a valid file path for 'pacman_conf'.".to_string());
        }

        if val.starts_with('/')
            || val.contains("..")
            || val.starts_with('-')
            || val
                .chars()
                .any(|c| !c.is_alphanumeric() && c != '.' && c != '/' && c != '_' && c != '-')
        {
            return Err("pacman_conf contains invalid characters, path traversal, or starts with a hyphen.\n\nHow to fix:\n  - Ensure 'pacman_conf' in 'profiledef.sh' only contains alphanumeric characters, '.', '_', '-', and '/' without path traversal ('..'), absolute paths ('/'), or leading hyphens.".to_string());
        }

        let conf_path = root.join(&val);
        if !conf_path.exists() {
            return Err(format!("The pacman config referenced in profiledef.sh does not exist: {}.\n\nHow to fix:\n  - Verify the path provided for 'pacman_conf' in 'profiledef.sh' is correct and the file exists.", conf_path.display()));
        }
        let conf_content = fs::read_to_string(&conf_path)
            .map_err(|err| format!("unable to read {}: {err}", conf_path.display()))?;
        if !conf_content.contains("DatabaseOptional") {
            return Err(format!("The pacman config referenced in profiledef.sh ({}) does not use DatabaseOptional.\n\nHow to fix:\n  - Open '{}'\n  - Ensure 'SigLevel = ... DatabaseOptional' is set to allow building the ISO.", conf_path.display(), conf_path.display()));
        }
    } else {
        return Err("pacman_conf is NOT set in profiledef.sh.\n\nHow to fix:\n  - Open 'profiledef.sh'\n  - Set 'pacman_conf' to the path of your pacman configuration file. This property is required by mkarchiso to build the image.".to_string());
    }

    if let Some(val) = bootmodes_val {
        for mode_str in val.split_whitespace() {
            let mode = mode_str.trim_matches(|c| c == '"' || c == '\'');

            if mode.starts_with('-')
                || mode
                    .chars()
                    .any(|c| !c.is_alphanumeric() && c != '.' && c != '-' && c != '_')
            {
                return Err("bootmodes contains invalid characters or starts with a hyphen (possible command injection).\n\nHow to fix:\n  - Ensure 'bootmodes' in 'profiledef.sh' only contains alphanumeric characters, '.', '-', and '_', and does not start with a hyphen.".to_string());
            }

            if !valid_bootmodes.contains(&mode) {
                return Err(format!("Invalid bootmode in profiledef.sh: '{}'.\n\nHow to fix:\n  - Open 'profiledef.sh'\n  - Update 'bootmodes' to only include valid modes.\n  Valid modes are:\n    - {}", mode, valid_bootmodes.join("\n    - ")));
            }
        }
    } else {
        return Err("The bootmodes array is missing in profiledef.sh.\n\nHow to fix:\n  - Open 'profiledef.sh'\n  - Define an array of valid 'bootmodes' (e.g., bootmodes=('uefi.grub' 'bios.syslinux')).".to_string());
    }

    Ok(())
}

fn strip_inline_comment(line: &str) -> &str {
    let mut in_single = false;
    let mut in_double = false;
    let mut escaped = false;
    for (idx, ch) in line.char_indices() {
        if escaped {
            escaped = false;
            continue;
        }
        match ch {
            '\\' if in_double => escaped = true,
            '\'' if !in_double => in_single = !in_single,
            '"' if !in_single => in_double = !in_double,
            '#' if !in_single && !in_double => return &line[..idx],
            _ => {}
        }
    }
    line
}

fn assert_required_files(root: &Path) -> Result<(), String> {
    for relative in REQUIRED_PROFILE_FILES {
        let path = root.join(relative);
        if !path.exists() {
            return Err(format!("missing required file: {}", path.display()));
        }
    }

    Ok(())
}

fn assert_mirrorlists_have_servers(root: &Path) -> Result<(), String> {
    let mirrorlists = [
        root.join("airootfs/etc/pacman.d/neos-mirrorlist"),
        root.join("airootfs/etc/pacman.d/chaotic-mirrorlist"),
    ];

    for path in mirrorlists {
        let file =
            File::open(&path).map_err(|err| format!("unable to open {}: {err}", path.display()))?;
        let mut reader = BufReader::new(file);

        let mut has_server = false;

        // Reusing a single String buffer prevents per-line memory allocations when scanning
        // potentially massive mirrorlists, significantly improving stream parsing performance.
        let mut raw_line = String::new();
        while reader
            .read_line(&mut raw_line)
            .map_err(|err| format!("unable to read {}: {err}", path.display()))?
            > 0
        {
            let trimmed = raw_line.trim();
            if !trimmed.is_empty() && !trimmed.starts_with('#') {
                if let Some(rest) = trimmed.strip_prefix("Server") {
                    let after_key = rest.trim_start();
                    if let Some(url_part) = after_key.strip_prefix('=') {
                        let url = url_part.trim();
                        if url.starts_with("https://") || url.starts_with("http://") {
                            has_server = true;
                            break; // Early exit once we find a valid active server entry
                        }
                    }
                }
            }
            raw_line.clear();
        }

        if !has_server {
            return Err(format!("{} has no active Server entries", path.display()));
        }
    }

    Ok(())
}

fn parse_package_file(path: &Path) -> Result<HashSet<String>, String> {
    let file =
        File::open(path).map_err(|err| format!("unable to open {}: {err}", path.display()))?;
    let mut reader = BufReader::new(file);

    let mut packages = HashSet::new();
    let mut duplicates = HashSet::new();

    // Reusing a single String buffer across the loop prevents per-line memory allocations,
    // which is critical for performance when parsing large package lists or skipping numerous comment sections.
    let mut raw_line = String::new();

    for index in 0.. {
        raw_line.clear();
        if reader
            .read_line(&mut raw_line)
            .map_err(|err| format!("unable to read {}: {err}", path.display()))?
            == 0
        {
            break;
        }

        let trimmed = raw_line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') {
            continue;
        }

        if trimmed.chars().any(|c| {
            !c.is_alphanumeric() && c != '-' && c != '_' && c != '.' && c != '@' && c != '+'
        }) {
            return Err(format!(
                "{}:{} contains invalid characters or whitespace in package entry (possible terminal injection)",
                path.display(),
                index + 1
            ));
        }

        if !packages.insert(trimmed.to_string()) {
            duplicates.insert(trimmed.to_string());
        }
    }

    if packages.is_empty() {
        return Err(format!("{} contains no packages", path.display()));
    }

    if !duplicates.is_empty() {
        let mut list: Vec<String> = duplicates.into_iter().collect();
        list.sort();
        return Err(format!(
            "{} contains duplicate package entries: {}",
            path.display(),
            list.join(", ")
        ));
    }

    Ok(packages)
}

fn assert_required_packages(parsed_files: &[(String, HashSet<String>)]) -> Result<(), String> {
    for (name, packages) in parsed_files {
        let mut missing = Vec::new();
        for required in REQUIRED_PACKAGES {
            if !packages.contains(required) {
                missing.push(required);
            }
        }

        if !missing.is_empty() {
            return Err(format!(
                "{name} is missing required packages: {}",
                missing.join(", ")
            ));
        }
    }

    Ok(())
}

fn assert_arch_specific_expectations(
    parsed_files: &[(String, HashSet<String>)],
) -> Result<(), String> {
    let x86 = parsed_files
        .iter()
        .find(|(name, _)| name.as_str() == "packages.x86_64")
        .map(|(_, pkgs)| pkgs)
        .ok_or_else(|| "missing package set for packages.x86_64".to_string())?;

    if !x86.contains("linux") && !x86.contains("linux-zen") && !x86.contains("linux-lts") {
        return Err(
            "packages.x86_64 must include at least one kernel (linux, linux-zen, or linux-lts)"
                .to_string(),
        );
    }

    Ok(())
}

fn build_summary(parsed_files: &[(String, HashSet<String>)]) -> String {
    let mut lines = Vec::new();

    for (name, packages) in parsed_files {
        lines.push(format!("- {name}: {} unique packages", packages.len()));
    }

    lines.join("\n")
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;
    use tempfile::tempdir;

    #[test]
    fn test_valid_profiledef() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="my_pacman.conf"
        bootmodes=('uefi.grub' 'bios.syslinux')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let pacman_conf_content = "DatabaseOptional";
        fs::write(root.join("my_pacman.conf"), pacman_conf_content).unwrap();

        assert!(assert_profiledef_properties(root).is_ok());
    }

    #[test]
    fn test_missing_pacman_conf_file() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="missing.conf"
        bootmodes=('uefi.grub')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let err = assert_profiledef_properties(root).unwrap_err();
        assert!(err.contains("does not exist"));
    }

    #[test]
    fn test_invalid_bootmode() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="my_pacman.conf"
        bootmodes=('uefi.grub' 'invalid.mode')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let pacman_conf_content = "DatabaseOptional";
        fs::write(root.join("my_pacman.conf"), pacman_conf_content).unwrap();

        let err = assert_profiledef_properties(root).unwrap_err();
        assert!(err.contains("Invalid bootmode"));
    }

    #[test]
    fn test_missing_database_optional() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="my_pacman.conf"
        bootmodes=('uefi.grub')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let pacman_conf_content = "SigLevel = Required";
        fs::write(root.join("my_pacman.conf"), pacman_conf_content).unwrap();

        let err = assert_profiledef_properties(root).unwrap_err();
        assert!(err.contains("does not use DatabaseOptional"));
    }

    #[test]
    fn test_path_traversal() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="../etc/pacman.conf"
        bootmodes=('uefi.grub')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let err = assert_profiledef_properties(root).unwrap_err();
        assert!(err.contains("invalid characters, path traversal, or starts with a hyphen"));
    }

    #[test]
    fn test_absolute_path() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="/etc/pacman.conf"
        bootmodes=('uefi.grub')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let err = assert_profiledef_properties(root).unwrap_err();
        assert!(err.contains("invalid characters, path traversal, or starts with a hyphen"));
    }

    #[test]
    fn test_bootmode_command_injection() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="my_pacman.conf"
        bootmodes=('uefi.grub' '`echo malicious`')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let pacman_conf_content = "DatabaseOptional";
        fs::write(root.join("my_pacman.conf"), pacman_conf_content).unwrap();

        let err = assert_profiledef_properties(root).unwrap_err();
        assert!(err.contains("bootmodes contains invalid characters or starts with a hyphen"));
    }

    #[test]
    fn test_package_file_terminal_injection() {
        let dir = tempdir().unwrap();
        let root = dir.path();
        let path = root.join("packages.x86_64");

        // Write a package name that contains an escape sequence to simulate terminal injection
        // \x1b is the escape character
        let package_content = "valid-package\n\x1b[31mmalicious-package\x1b[0m\nanother-valid";
        fs::write(&path, package_content).unwrap();

        let err = parse_package_file(&path).unwrap_err();
        assert!(err.contains("contains invalid characters or whitespace in package entry (possible terminal injection)"));
    }

    #[test]
    fn test_pacman_conf_leading_hyphen() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="-my_pacman.conf"
        bootmodes=('uefi.grub')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let err = assert_profiledef_properties(root).unwrap_err();
        assert!(err.contains("invalid characters, path traversal, or starts with a hyphen"));
    }

    #[test]
    fn test_bootmode_leading_hyphen() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="my_pacman.conf"
        bootmodes=('-uefi.grub')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let pacman_conf_content = "DatabaseOptional";
        fs::write(root.join("my_pacman.conf"), pacman_conf_content).unwrap();

        let err = assert_profiledef_properties(root).unwrap_err();
        assert!(err.contains("invalid characters or starts with a hyphen"));
    }

    #[test]
    fn test_assert_required_packages_all_present() {
        let mut packages = HashSet::new();
        for req in REQUIRED_PACKAGES {
            packages.insert(req.to_string());
        }
        // Add some extra packages too
        packages.insert("extra-package".to_string());

        let parsed_files = vec![("packages.x86_64".to_string(), packages)];

        assert!(assert_required_packages(&parsed_files).is_ok());
    }

    #[test]
    fn test_assert_required_packages_missing_some() {
        let mut packages = HashSet::new();
        // Missing "sudo" and "vim"
        for req in ["base", "mkinitcpio", "mkinitcpio-archiso", "networkmanager"] {
            packages.insert(req.to_string());
        }

        let parsed_files = vec![("packages.x86_64".to_string(), packages)];

        let err = assert_required_packages(&parsed_files).unwrap_err();
        assert!(err.contains("packages.x86_64 is missing required packages:"));
        assert!(err.contains("sudo"));
        assert!(err.contains("vim"));
    }

    #[test]
    fn test_last_definition_wins() {
        let dir = tempdir().unwrap();
        let root = dir.path();

        let profiledef_content = r#"
        pacman_conf="bad_pacman.conf"
        pacman_conf="my_pacman.conf"
        bootmodes=('invalid')
        bootmodes=('uefi.grub')
        "#;
        fs::write(root.join("profiledef.sh"), profiledef_content).unwrap();

        let pacman_conf_content = "DatabaseOptional";
        fs::write(root.join("my_pacman.conf"), pacman_conf_content).unwrap();

        assert!(assert_profiledef_properties(root).is_ok());
    }

    fn write_calamares_settings(root: &Path, content: &str) {
        let settings = root.join(CALAMARES_SETTINGS);
        fs::create_dir_all(settings.parent().unwrap()).unwrap();
        fs::write(settings, content).unwrap();
    }

    #[test]
    fn test_calamares_module_configs_exist() {
        let dir = tempdir().unwrap();
        let root = dir.path();
        write_calamares_settings(
            root,
            "instances:\n- module: shellprocess\n  config: shellprocess.conf\n",
        );
        let modules = root.join(CALAMARES_MODULES_DIR);
        fs::create_dir_all(&modules).unwrap();
        fs::write(modules.join("shellprocess.conf"), "\n").unwrap();

        assert!(assert_calamares_module_configs(root).is_ok());
    }

    #[test]
    fn test_calamares_module_config_missing_from_profile() {
        let dir = tempdir().unwrap();
        let root = dir.path();
        write_calamares_settings(root, "config: missing.conf\n");

        let err = assert_calamares_module_configs(root).unwrap_err();
        assert!(err.contains("missing.conf"));
        assert!(err.contains("expected file is missing"));
    }

    #[test]
    fn test_calamares_module_config_rejects_nested_path() {
        let dir = tempdir().unwrap();
        let root = dir.path();
        write_calamares_settings(root, "config: ../outside.conf\n");

        let err = assert_calamares_module_configs(root).unwrap_err();
        assert!(err.contains("unsafe Calamares module config"));
    }
}
