#!/usr/bin/env python3
import argparse,subprocess
SERVICES={'ssh':['frimps-v6-sshws','frimps-v6-payloadgate','frimps-v6-tlsmux'], 'slowdns':['frimps-slowdns'], 'hysteria1':['hysteria1-server'], 'xray':['frimps-xray']}
def main():
 p=argparse.ArgumentParser();p.add_argument('action',choices=['status','restart']);p.add_argument('protocol',choices=list(SERVICES));a=p.parse_args()
 subprocess.run(['systemctl',a.action,*SERVICES[a.protocol],'--no-pager'],check=True)
if __name__=='__main__':main()
