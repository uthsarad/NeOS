# frozen_string_literal: true

require 'fileutils'
require 'open3'
require 'set'

module Neos
  module Tasks
    VERSION = File.read(File.expand_path('../VERSION', __dir__)).strip.freeze

    class << self
      # Profile auditing was consolidated into tools/neos-profile-audit (Rust).
      # The former Ruby duplicate (audit_profile) is gone; this guard keeps the
      # Rakefile contract intact and fails if the duplicate is re-introduced.
      def audit_ownership_guard(root_dir = '.')
        rust_main = File.join(root_dir, 'tools/neos-profile-audit/src/main.rs')
        raise 'tools/neos-profile-audit/src/main.rs is missing — the canonical NeOS profile auditor' unless File.exist?(rust_main)
        raise 'Duplicate Ruby profile audit re-introduced: audit_profile must stay removed (owned by tools/neos-profile-audit)' if method_defined?(:audit_profile) || respond_to?(:audit_profile)

        puts "\e[1;32m✓ Profile auditing owned by tools/neos-profile-audit (Rust) — single source of truth confirmed\e[0m"
        true
      end

      def generate_manifests(root_dir = '.')
        puts "\e[1;36m[Ruby::Manifest]\e[0m Regenerating netinstall manifests..."
        # Pass argv array directly so root_dir is never parsed by /bin/sh (CWE-78).
        script = File.join(root_dir, 'tools/gen-manifests.sh')
        system('bash', script, root_dir) || raise('Failed to generate manifests')
      end

      def run_tests(root_dir = '.')
        puts "\e[1;36m[Ruby::TestRunner]\e[0m Executing NeOS verification suite..."
        test_scripts = Dir.glob(File.join(root_dir, 'tests/verify_*.sh')).sort
        raise 'No verification scripts found' if test_scripts.empty?

        failed = []
        skipped = 0
        timed_out = []
        passed = 0

        test_scripts.each do |script|
          name = File.basename(script)
          if %w[verify_iso_calamares_libs.sh verify_iso_smoketest.sh].include?(name)
            puts "  • Skipping #{name} (requires built ISO)"
            skipped += 1
            next
          end
          print "  • Running #{name}... "
          budget = name.match?(/rust|go_|ruby|csharp/) ? '420s' : '120s'
          output, status = Open3.capture2e('timeout', budget, 'bash', script)
          if status.exitstatus == 124
            timed_out << name
            puts "TIMED OUT (#{budget})"
          elsif status.success?
            passed += 1
            puts "\e[1;32mPASSED\e[0m"
          else
            puts "\e[1;31mFAILED\e[0m"
            $stderr.puts(output) unless output.strip.empty?
            failed << name
          end
        end

        puts "Discovered: #{test_scripts.size}, passed: #{passed}, skipped: #{skipped}, failed: #{failed.size}, timed out: #{timed_out.size}"
        raise "Verification failed: #{(failed + timed_out).join(', ')}" unless failed.empty? && timed_out.empty?

        true
      end
    end
  end
end

if __FILE__ == $PROGRAM_NAME
  case ARGV[0]
  when 'audit'
    Neos::Tasks.audit_ownership_guard(ARGV[1] || '.')
  when 'manifest'
    Neos::Tasks.generate_manifests(ARGV[1] || '.')
  when 'test'
    Neos::Tasks.run_tests(ARGV[1] || '.')
  when '-h', '--help', 'help', nil
    puts "Usage: ruby tools/neos_tasks.rb [audit|manifest|test]\n  (audit verifies the canonical Rust auditor in tools/neos-profile-audit)"
  else
    warn "Unknown command: #{ARGV[0]}"
    warn "Usage: ruby tools/neos_tasks.rb [audit|manifest|test]\n  (audit verifies the canonical Rust auditor in tools/neos-profile-audit)"
    exit 1
  end
end
