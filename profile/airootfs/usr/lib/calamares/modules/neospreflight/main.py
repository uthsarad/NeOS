"""Reject an unusable installation source before Calamares touches the disk."""
import subprocess

import libcalamares


def pretty_name():
    return 'Checking NeOS installation files and package sources'


def run():
    try:
        result = subprocess.run(['/usr/local/bin/neos-pacstrap', '--preflight'],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, errors='replace', check=False)
    except OSError as error:
        return ('Cannot start installation checks', str(error))
    libcalamares.utils.debug(result.stdout)
    if result.returncode:
        return ('Installation stopped before partitioning',
                result.stdout.strip()[-800:] or 'Check the installation medium and network.')
    return None
