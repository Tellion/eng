#!/usr/bin/env python3
"""Remove only retired ENG script entrypoints, with a private rollback copy."""
import argparse
import datetime as dt
import json
import os
from pathlib import Path
import shutil


def main():
    p=argparse.ArgumentParser()
    p.add_argument('--apply',action='store_true')
    args=p.parse_args()
    if os.geteuid()!=0:
        p.error('Run as root')
    names=json.loads(Path(__file__).with_name('retired-entrypoints.json').read_text())
    root=Path('/usr/local/lib/frimps-v6')
    candidates=[]
    for name in names:
        if not isinstance(name,str) or Path(name).name!=name or Path(name).suffix not in ('.sh','.py'):
            raise ValueError('Invalid retirement manifest')
        target=root/name
        if target.is_symlink():
            raise ValueError('Refusing symlink retirement: '+name)
        if target.is_file():
            if target.stat().st_uid!=0:
                raise ValueError('Refusing non-root-owned file: '+name)
            candidates.append(target)
    if not args.apply:
        print('Retired ENG entrypoints present: '+str(len(candidates))+'. Use --apply to back up and remove these scripts only.')
        return
    if candidates:
        backup=Path('/var/backups/frimps-v6')/('retired-scripts-'+dt.datetime.now(dt.timezone.utc).strftime('%Y%m%dT%H%M%SZ'))
        backup.mkdir(parents=True,mode=0o700)
        for target in candidates:
            shutil.copy2(target,backup/target.name)
            target.unlink()
    print('Removed '+str(len(candidates))+' retired ENG script entrypoints; account stores were not touched.')


if __name__=='__main__':
    main()
