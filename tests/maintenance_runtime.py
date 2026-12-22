"""Run the actual decision paths, never a host installation or update."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import yaml

ROOT = Path('profile/airootfs').resolve()
BIN = ROOT / 'usr/local/bin'


class Runtime(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.work = Path(tmp.name)
        self.env = dict(os.environ, PATH=f'{tmp.name}:/usr/bin:/bin', WORK=tmp.name,
                        TMPDIR=tmp.name, NEOS_AUTOUPDATE_ACTIVE='')
        self.stub('logger', ':')

    def stub(self, name, body):
        path = self.work / name
        path.write_text('#!/bin/bash\n' + body + '\n')
        path.chmod(0o755)

    def execute(self, script, *args, status=0, **env):
        result = subprocess.run(['bash', '-c', script, 'test', *args], env={**self.env, **env},
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=10)
        self.assertEqual(status, result.returncode, result.stdout)
        return result.stdout

    def test_preflight(self):
        conf = ROOT / 'etc/calamares'
        phases = yaml.safe_load((conf / 'settings.conf').read_text())['sequence']
        jobs = next(step['exec'] for step in phases if 'exec' in step)
        self.assertEqual(jobs[:2], ['neospreflight', 'partition'])
        self.assertTrue((conf / 'modules/neospreflight/main.py').is_file())
        self.assertEqual(yaml.safe_load((conf / 'modules/partition.conf').read_text())['availableFileSystemTypes'], ['btrfs'])
        overlay = self.work / 'overlay'
        script = (BIN / 'neos-pacstrap').read_text().replace('/etc/calamares/neos-overlay.txt', str(overlay))
        script = script.replace('/etc/calamares/neos-packages.txt', str(conf / 'neos-packages.txt'))
        script = script.replace('"/$entry"', f'"{ROOT}/$entry"').replace('/run/archiso/bootmnt/neos/pkg', str(self.work))
        self.stub('pacman', '''
echo "$*" >> "$WORK/calls"
if [[ $* == *' -Sy' ]]; then [[ $ONLINE == yes || $* == *offline.conf* ]]; exit; fi
echo base.pkg.tar.zst''')
        self.assertIn('Missing NeOS overlay', self.execute(script, '--preflight', status=1))
        overlay.write_text('etc/os-release\n')
        self.assertIn('Incomplete overlay', self.execute(script, '--preflight', status=1))
        self.assertFalse((self.work / 'calls').exists())
        overlay.write_bytes((conf / 'neos-overlay.txt').read_bytes())
        self.assertIn('no offline repository', self.execute(script, '--preflight', status=1))
        self.assertIn('ready: online', self.execute(script, '--preflight', ONLINE='yes'))
        (self.work / 'neos.db').write_text('index')
        self.assertIn('incomplete', self.execute(script, '--preflight', status=1))
        (self.work / 'base.pkg.tar.zst').write_text('data')
        self.assertIn('ready: offline', self.execute(script, '--preflight'))

    def test_updates(self):
        script = (BIN / 'neos-autoupdate.sh').read_text().replace('export PATH=', 'export UNUSED=')
        script = script.replace('    check_root\n', '').replace('/var/log/neos-autoupdate.log', '$WORK/log')
        script = script.replace('/run/neos-autoupdate.lock', '$WORK/lock').replace('/var/lib/pacman/db.lck', '$WORK/db.lck')
        self.stub('loginctl', ':')
        self.stub('stat', 'echo "${FS:-btrfs}"')
        self.stub('df', 'echo header; echo "disk 1 2 ${SPACE:-9999999} 3 /"')
        self.stub('snapper', '''case "$*" in
            *list) [[ $FAIL != config ]] ;;
            *'--type pre '*) echo "${ID:-42}"; [[ $FAIL != pre ]] ;;
            *'--type post --pre-number 42 '*) [[ $FAIL != post ]] ;;
            *) exit 1 ;;
        esac''')
        self.stub('pacman', 'touch "$WORK/updated"; [[ $NEOS_AUTOUPDATE_ACTIVE == 1 && $FAIL != upgrade ]]')
        lock = self.work / 'db.lck'
        lock.touch()
        self.execute(script, status=10)
        lock.unlink()
        for status, env in [(11, dict(FAIL='config')), (12, dict(FS='ext4')), (1, dict(SPACE='100')),
                            (1, dict(FAIL='pre')), (1, dict(ID='error 42')), (1, dict(ID='0'))]:
            self.execute(script, status=status, **env)
        self.assertFalse((self.work / 'updated').exists())
        self.execute(script, status=1, FAIL='upgrade')
        partial = self.execute(script, status=13, FAIL='post')
        self.assertIn('Pre-update snapshot: 42', partial)
        self.assertNotIn('completed successfully', partial)
        self.assertIn('completed successfully', self.execute(script))

    def test_update_dialog(self):
        script = (BIN / 'neos-operations-hub').read_text().replace('export PATH=', 'export UNUSED=')
        script = script.replace('if (( EUID == 0 ));', 'if false;').replace('/usr/bin/kdialog', 'kdialog')
        start = script.index('run_privileged() {')
        script = script[:start] + 'run_privileged() { return "$STATUS"; }' + script[script.index('\n}', start)+2:]
        self.stub('kdialog', 'case "$*" in *--menu*) echo 7 ;; *--progressbar*) ;; *) echo "$*" ;; esac')
        for code, text in [(0, 'Update Complete'), (10, 'active'), (11, 'Snapper'),
                           (12, 'Btrfs'), (13, 'Snapshot Incomplete'), (1, 'Update Failed')]:
            dialog = self.execute(script, STATUS=str(code))
            self.assertIn(text, dialog)
            if code:
                self.assertNotIn('Update Complete', dialog)

    def test_manual_snapshot_pair(self):
        script = (ROOT / 'usr/share/neos/snapshot-hook.sh').read_text().replace('/run/neos-pacman-pre-snap.id', '$WORK/id')
        self.stub('stat', 'echo btrfs')
        self.stub('snapper', 'echo "$*" >> "$WORK/events"; echo 17; [[ $FAIL != yes ]]')
        self.execute(script, 'pre', NEOS_AUTOUPDATE_ACTIVE='1')
        self.assertFalse((self.work / 'events').exists())
        self.assertIn('warning', self.execute(script, 'pre', FAIL='yes'))
        self.execute(script, 'pre')
        self.assertIn('warning', self.execute(script, 'post', FAIL='yes'))
        self.assertIn('--pre-number 17', (self.work / 'events').read_text())
        self.assertFalse((self.work / 'id').exists())

    def test_embedding(self):
        script = Path('tools/embed-install-repo.sh').read_text()
        iso = self.work / 'staged.iso'
        iso.write_text('original')
        for name in ('neos.db', 'neos.db.tar.zst', 'base.pkg.tar.zst'):
            (self.work / name).write_text('data')
        self.stub('xorriso', '''[[ $FAIL != yes ]] || exit 3
while [[ $1 != -outdev ]]; do shift; done; echo patched > "$2"''')
        self.stub('bsdtar', '''echo neos/pkg/neos.db; echo neos/pkg/neos.db.tar.zst
if [[ $MISSING != yes ]]; then echo neos/pkg/base.pkg.tar.zst; fi''')
        self.execute(script, iso, self.work, status=3, FAIL='yes')
        self.execute(script, iso, self.work, status=1, MISSING='yes')
        self.assertEqual(iso.read_text(), 'original')
        self.execute(script, iso, self.work)
        self.assertEqual(iso.read_text().strip(), 'patched')


if __name__ == '__main__':
    unittest.main()
