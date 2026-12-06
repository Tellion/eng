'use strict';
const byId = id => document.getElementById(id);
let csrf = '', lastOutput = '', busy = false, viewEpoch = 0;
let centralMode = false, centralUrl = '';
let uuidContext = '';
function selectedServer() { return byId('server').value; }
function targetName() {
  const option = [...byId('server').options].find(item => item.value === selectedServer());
  return option ? option.textContent : 'Choose a server';
}
function updateTarget() {
  byId('target-name').textContent = targetName();
  byId('revoke-server').disabled = !centralMode || !selectedServer() || selectedServer() === 'local';
}
async function refreshServers() {
  if (!centralMode) return;
  const result = await request('/api/servers');
  const previous = selectedServer();
  byId('server').replaceChildren(...result.servers.map(server =>
    new Option(server.label + (server.local ? ' · this VPS' : server.ready ? ' · ready' : server.online ? ' · busy / reconnecting' : ' · offline'), server.id)));
  byId('server').value = result.servers.some(server => server.id === previous) ? previous : '';
  updateTarget();
}
byId('server').onchange = () => { changeAccountSystem(); updateTarget(); clearDashboard(); refreshDashboard(); };
byId('refresh-servers').onclick = () => refreshServers().catch(error => {byId('message').textContent=error.message;});
byId('pairing').onsubmit = async event => {
  event.preventDefault();
  if (busy) return;
  const epoch=viewEpoch;
  byId('pair-server').disabled = true;
  try {
    const result = await request('/api/pairing-code', {label:byId('server-name').value.trim()});
    if (epoch !== viewEpoch) return;
    clearOutput();
    lastOutput = 'Server: '+result.label+'\nCentral URL: '+centralUrl+'\nSingle-use pairing code: '+result.code+
      '\nExpires in 15 minutes. Keep this code private.\n\nOn the target NewDevs VPS run:\nbash ./panel-agent-install.sh --central '+centralUrl+'\nThen enter this pairing code when prompted.';
    byId('output').textContent=lastOutput;
    for(const id of ['download','copy','clear'])byId(id).disabled=false;
    byId('message').textContent='Pairing code created. Refresh servers after the VPS has joined.';
  } catch(error) {if(epoch===viewEpoch)byId('message').textContent=error.message;}
  finally {byId('pair-server').disabled=false;}
};
byId('revoke-server').onclick = async () => {
  if(busy || selectedServer()==='local' || !selectedServer())return;
  if(!confirm('Remove central management access for '+targetName()+'? Its VPN accounts will remain running. Already delivered operations cannot be cancelled.'))return;
  try {
    const result=await request('/api/revoke-server',{server:selectedServer()});
    changeAccountSystem(); await refreshServers(); byId('message').textContent=result.output;
  } catch(error) {byId('message').textContent=error.message;}
};
function clearOutput() {
  lastOutput = ''; byId('output').textContent = '';
  for (const id of ['download','copy','clear']) byId(id).disabled = true;
}
function selectedProtocol() {
  return byId('protocol').value;
}
function updateFields() {
  const group = byId('protocol').value === 'ssh', protocol = selectedProtocol();
  byId('auth-field').hidden = true;
  for (const option of byId('action').options) {
    option.hidden = option.disabled = (option.value === 'share' && protocol !== 'certificate') ||
      (option.value === 'export' && protocol === 'ssh') ||
      (['obfs','show-obfs'].includes(option.value) && protocol !== 'hysteria1');
  }
  if ([...byId('action').options].some(option => option.value === byId('action').value && option.disabled)) byId('action').value = 'list';
  const action = byId('action').value, validity = action === 'create' || action === 'renew';
  const editing = action === 'edit', credentialAction = action === 'create' || editing;
  const needsUUID = credentialAction && ['vless','vmess','combined'].includes(protocol);
  const mode = byId('uuid-mode');
  if (mode) {
    byId('uuid-mode-field').hidden = !needsUUID; mode.disabled = !needsUUID;
    for (const option of mode.options) if (option.value === 'keep') option.disabled = option.hidden = !editing;
    if (uuidContext !== protocol+':'+action) mode.value = editing ? 'keep' : 'generate';
    uuidContext = protocol+':'+action;
  }
  for (const [id, protocols] of [['uuid',['vless','vmess','combined']],['sskey',['shadowsocks','combined']],['obfs',['hysteria1']]]) {
    const field = byId(id); if (!field) continue;
    const needed = id === 'obfs' ? protocol === 'hysteria1' && action === 'obfs' :
      credentialAction && protocols.includes(protocol) && (id !== 'uuid' || !mode || mode.value === 'custom');
    byId(id+'-field').hidden = !needed; field.disabled = !needed; field.required = needed && (!editing || id === 'uuid');
    if (!needed) field.value = '';
  }
  const needsPassword = credentialAction && ['ssh','hysteria1','trojan','combined'].includes(protocol);
  const needsName = !['list','obfs','show-obfs'].includes(action) && !(protocol === 'hysteria1' && action === 'create');
  byId('name-field').hidden = !needsName; byId('name').required = needsName; byId('name').disabled = !needsName;
  byId('days-field').hidden = !validity; byId('days').disabled = !validity;
  byId('password-field').hidden = !needsPassword; byId('password').disabled = !needsPassword;
  byId('password').required = needsPassword && (!editing || ['ssh','hysteria1'].includes(protocol));
  if (!needsPassword) byId('password').value = '';
  byId('account-help').textContent = group ? 'One password account serves SSH, WebSocket, SSL/TLS and SlowDNS/DNSTT.' : protocol === 'hysteria1' ? 'Set the default OBFS once, then create accounts using only auth and validity. Every new account displays the saved OBFS.' : 'Uses the existing NewDevs account manager for this protocol.';
  if (action === 'obfs') byId('account-help').textContent = 'This changes OBFS for every Hysteria account and restarts the UDP listener. Update all clients to use the new value.';
  if (editing) byId('account-help').textContent = 'Edit credentials for this existing account. Blank optional fields keep their current values. Use Renew to change validity. Credential updates may disconnect active sessions.';
}
function changeAccountSystem() {
  byId('password').value = ''; if (byId('obfs')) byId('obfs').value=''; viewEpoch++; clearOutput();
  updateFields();
}
byId('protocol').onchange = changeAccountSystem;
byId('auth').onchange = changeAccountSystem;
byId('action').onchange = () => { viewEpoch++; clearOutput(); updateFields(); };
if (byId('uuid-mode')) byId('uuid-mode').onchange = updateFields;
function signedIn(value) {
  byId('login').hidden = value; byId('workspace').hidden = !value; byId('logout').hidden = !value;
  if (!value) { viewEpoch++; clearOutput(); clearDashboard(); }
  else if (byId('message').textContent === 'Sign in to begin.') byId('message').textContent = 'Ready. Choose an account operation or check service status.';
}
async function request(path, data) {
  const options = data === undefined ? {} : {method:'POST', headers:{'Content-Type':'application/json','X-CSRF-Token':csrf},body:JSON.stringify(data)};
  const response = await fetch(path, options);
  const result = await response.json();
  if (response.status === 401 && path !== '/api/login') { signedIn(false); csrf=''; }
  if (!response.ok) throw new Error(result.error || result.output || 'Operation failed');
  return result;
}
byId('login').onsubmit = async event => {
  event.preventDefault();
  try { const result = await request('/api/login',{username:byId('admin').value,password:byId('secret').value,otp:byId('otp').value}); csrf=result.csrf; signedIn(true); await refreshServers(); refreshDashboard(); byId('message').textContent='Signed in. Sessions expire after 30 minutes.'; }
  catch (error) { byId('message').textContent=error.message; }
  finally { byId('secret').value=''; byId('otp').value=''; }
};
async function operate(data) {
  if (busy) return;
  if (!selectedServer()) {byId('message').textContent='Choose the target VPS first.';return;}
  busy=true; const epoch=viewEpoch;
  const target=selectedServer(), label=targetName();
  for (const id of ['run','protocol','auth','action','status','server','refresh-servers','pair-server','revoke-server']) byId(id).disabled=true;
  byId('message').textContent='Working on '+label+'…'; clearOutput();
  try {
    const result=await request('/api/action',{...data,server:target});
    if (epoch !== viewEpoch) return;
    lastOutput=result.output; byId('output').textContent=lastOutput;
    for (const id of ['download','copy','clear']) byId(id).disabled=!lastOutput;
    byId('message').textContent='Completed on '+label+'.';
  }
  catch (error) { if (epoch === viewEpoch) byId('message').textContent=error.message; }
  finally {
    busy=false;
    for (const id of ['run','protocol','auth','action','status','server','refresh-servers','pair-server']) byId(id).disabled=false;
    updateTarget();
    byId('password').value=''; for (const id of ['uuid','sskey','obfs']) if (byId(id)) byId(id).value='';
    if (['create','edit','renew','delete'].includes(data.action)) refreshDashboard();
  }
}
byId('accounts').onsubmit = event => {
  event.preventDefault();
  const data={protocol:selectedProtocol(),action:byId('action').value,name:byId('name').disabled ? '' : byId('name').value,days:Number(byId('days').value),password:byId('password').disabled ? '' : byId('password').value};
  for (const id of ['uuid','sskey','obfs']) if (byId(id) && !byId(id).disabled) data[id] = byId(id).value;
  if (byId('uuid-mode') && !byId('uuid-mode').disabled) data.uuidMode = byId('uuid-mode').value;
  if (!['list','obfs','show-obfs'].includes(data.action) && !(data.protocol==='hysteria1'&&data.action==='create') && !data.name) { byId('message').textContent='Enter an account name.'; return; }
  if (data.action==='obfs' && !confirm('Change OBFS for all Hysteria accounts? The UDP listener will restart, and every client must use the new OBFS.')) return;
  if (data.action==='delete' && !confirm('Delete '+data.name+' from '+data.protocol+' on '+targetName()+'?')) return;
  if (data.action==='export' && !confirm('Display private account credentials from '+targetName()+' on this screen?')) return;
  operate(data);
};
byId('status').onclick=()=>operate({action:'status'});
byId('logout').onclick=async()=>{ try{await request('/api/logout',{});}finally{csrf='';signedIn(false);byId('message').textContent='Signed out.';} };
byId('copy').onclick=async()=>{
  if (!lastOutput) return;
  try { await navigator.clipboard.writeText(lastOutput); byId('message').textContent='Copied to clipboard.'; }
  catch { byId('message').textContent='Clipboard access unavailable. Select the result to copy it manually.'; }
};
byId('clear').onclick=()=>{clearOutput();byId('message').textContent='Result cleared.';};
byId('download').onclick=()=>{const url=URL.createObjectURL(new Blob([lastOutput],{type:'text/plain'}));const a=document.createElement('a');a.href=url;a.download='eng-account-export.txt';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);};
updateFields();
updateTarget();
request('/api/info').then(info=>{
  centralMode=Boolean(info.central);centralUrl=info.origin || '';
  if(centralMode){byId('scope-label').textContent='YOUR SERVER WORKSPACE';byId('page-title').textContent='Your servers, organized.';byId('page-description').textContent='Manage accounts across your connected VPS servers.';}
  byId('central-controls').hidden=!centralMode;
  byId('otp-field').hidden=!info.otpRequired;
  byId('otp').disabled=!info.otpRequired;byId('otp').required=Boolean(info.otpRequired);
  return request('/api/session');
}).then(async result=>{csrf=result.csrf;signedIn(true);await refreshServers();refreshDashboard();}).catch(()=>signedIn(false));

// Read-only overview uses the same session, CSRF token and selected VPS as account actions.
let dashboardRows = [], dashboardLoading = false, dashboardGeneration = 0;
function clearDashboard() {
  dashboardGeneration++; dashboardRows=[];
  if (!byId('account-rows')) return;
  byId('account-rows').replaceChildren();
  for(const key of ['total','active','expiring','expired','memory','disk','load','uptime']) byId('metric-'+key).textContent='—';
  byId('memory-progress').value=0;byId('disk-progress').value=0;
  byId('dashboard-updated').textContent='Refresh to load server data.';
  byId('account-count').textContent='';byId('dashboard-error').textContent='';
}
function renderDashboardRows() {
  const body=byId('account-rows');if(!body)return;
  const search=byId('account-search').value.trim().toLowerCase(),filter=byId('account-filter').value;
  const rows=dashboardRows.filter(r=>(filter==='all'||(filter==='active'?r.status==='active'||r.status==='expiring':r.status===filter))&&(r.name+' '+r.protocol).toLowerCase().includes(search));
  body.replaceChildren();
  for(const row of rows){
    const tr=document.createElement('tr');
    for(const value of [row.name,row.protocol,row.expiresAt]){const td=document.createElement('td');td.textContent=value;tr.append(td);}
    const status=document.createElement('td'),badge=document.createElement('span');badge.className='state-badge '+(['active','expired','expiring'].includes(row.status)?row.status:'unknown');badge.textContent=row.status;status.append(badge);tr.append(status);
    const actions=document.createElement('td');
    for(const action of ['details','edit','renew','delete']){const b=document.createElement('button');b.className='button secondary small';b.textContent={details:'Details',edit:'Edit',renew:'Renew',delete:'Delete'}[action];b.disabled=busy;b.onclick=()=>{
      if(busy)return;
      const protocol=row.managementProtocol||row.protocol;
      byId('protocol').value=protocol;byId('auth').value='ssh';changeAccountSystem();byId('action').value=action;updateFields();byId('name').value=row.name;byId('days').value='30';
      if(action==='details'){operate({protocol,action,name:row.name});byId('output').scrollIntoView({behavior:'smooth',block:'center'});return;}
      byId('accounts').scrollIntoView({behavior:'smooth',block:'center'});byId(action==='renew'?'days':action==='edit'&&['ssh','hysteria1'].includes(protocol)?'password':'run').focus();
    };actions.append(b);}tr.append(actions);body.append(tr);
  }
  byId('account-count').textContent=rows.length+' of '+dashboardRows.length+' protocol identities shown';
}
function metricBytes(n){return n==null?'Unavailable':(n/1073741824).toFixed(1)+' GB';}
async function refreshDashboard(){
  if(!byId('dashboard-refresh')||dashboardLoading||busy||byId('workspace').hidden)return;
  const target=selectedServer();if(!target)return;
  dashboardLoading=true;const generation=++dashboardGeneration,epoch=viewEpoch;
  byId('dashboard-refresh').disabled=true;byId('dashboard-error').textContent='';
  try{
    const result=await request('/api/action',{action:'dashboard',server:target});
    if(generation!==dashboardGeneration||epoch!==viewEpoch||target!==selectedServer())return;
    const data=JSON.parse(result.output);if(!Array.isArray(data.accounts)||!data.metrics)throw new Error('Update this VPS agent to enable the overview.');
    dashboardRows=data.accounts;const m=data.metrics;
    byId('metric-total').textContent=dashboardRows.length;
    byId('metric-active').textContent=dashboardRows.filter(r=>r.status==='active'||r.status==='expiring').length;
    byId('metric-expiring').textContent=dashboardRows.filter(r=>r.status==='expiring').length;
    byId('metric-expired').textContent=dashboardRows.filter(r=>r.status==='expired').length;
    byId('metric-memory').textContent=m.memoryAvailable==null?'Unavailable':metricBytes(m.memoryTotal-m.memoryAvailable)+' / '+metricBytes(m.memoryTotal);
    byId('memory-progress').value=m.memoryTotal?100*(m.memoryTotal-m.memoryAvailable)/m.memoryTotal:0;
    byId('metric-disk').textContent=metricBytes(m.diskUsed)+' / '+metricBytes(m.diskTotal);byId('disk-progress').value=m.diskTotal?100*m.diskUsed/m.diskTotal:0;
    byId('metric-load').textContent=m.load1==null?'Unavailable':m.load1.toFixed(2)+' / '+m.cpuCount;
    byId('metric-uptime').textContent=m.uptimeSeconds==null?'Uptime unavailable':'Uptime '+Math.floor(m.uptimeSeconds/86400)+'d '+Math.floor(m.uptimeSeconds%86400/3600)+'h';
    byId('dashboard-updated').textContent='Updated '+new Date(data.updatedAt).toLocaleString()+' · '+targetName();
    byId('dashboard-error').textContent=(data.warnings||[]).join('. ');renderDashboardRows();
  }catch(error){if(generation===dashboardGeneration&&epoch===viewEpoch)byId('dashboard-error').textContent=error.message;}
  finally{dashboardLoading=false;byId('dashboard-refresh').disabled=false;}
}
if(byId('dashboard-refresh')){
  byId('dashboard-refresh').onclick=refreshDashboard;
  byId('account-search').oninput=renderDashboardRows;byId('account-filter').onchange=renderDashboardRows;
  byId('new-account').onclick=()=>{if(busy)return;byId('action').value='create';updateFields();byId('accounts').scrollIntoView({behavior:'smooth'});byId('name').focus();};
}
