#!/usr/bin/env python3
"""Read-only SlowDNS connection details for existing SSH account summaries."""
import argparse
from pathlib import Path
def main():
 p=argparse.ArgumentParser();p.add_argument('--state-dir');p.add_argument('--ip');p.add_argument('--ns');p.add_argument('--auth', choices=('password',), default='password');a=p.parse_args()
 print('  SlowDNS NS : '+str(a.ns))
 key=Path('/etc/slowdns/server.pub')
 print('  Public key : '+(key.read_text().strip() if key.exists() else 'Not installed'))
 print('  SlowDNS SSH: same SSH username and password')
if __name__=='__main__':main()
