'use strict';
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict'),path=require('node:path');
function element(){return {value:'',hidden:false,disabled:false,textContent:'',children:[],append(...v){this.children.push(...v);},replaceChildren(...v){this.children=[...v];},focus(){},scrollIntoView(){}};}
const ids=['dashboard-refresh','dashboard-error','dashboard-updated','account-rows','account-count','account-search','account-filter','memory-progress','disk-progress','workspace','new-account','protocol','auth','action','name','days','run','accounts',...['total','active','expiring','expired','memory','disk','load','uptime'].map(k=>'metric-'+k)];
const nodes=Object.fromEntries(ids.map(id=>[id,element()]));nodes['account-filter'].value='all';
let target='local',calls=[],prepared=0,finish;
const data={accounts:[{name:'<img src=x onerror=alert(1)>',protocol:'ssh',expiresAt:'2099-01-01',status:'active'},{name:'soon',protocol:'vless',expiresAt:'2099-01-01',status:'expiring'}],metrics:{memoryTotal:1024,memoryAvailable:512,diskTotal:2048,diskUsed:1024,load1:.25,cpuCount:2,uptimeSeconds:3600},warnings:[],updatedAt:'2026-12-05T00:00:00Z'};
const context=vm.createContext({document:{createElement:element},byId:id=>nodes[id],selectedServer:()=>target,targetName:()=>target,busy:false,viewEpoch:0,request:async(url,payload)=>{calls.push(payload);return {output:JSON.stringify(data)};},changeAccountSystem:()=>prepared++,updateFields:()=>{},console});
const source=fs.readFileSync(path.join(__dirname,'../panel.js'),'utf8');vm.runInContext(source.slice(source.indexOf('// Read-only overview')),context);
async function main(){
 await context.refreshDashboard();assert.equal(nodes['account-rows'].children.length,2);assert.equal(nodes['metric-active'].textContent,2);assert.equal(calls[0].server,'local');
 assert.equal(nodes['account-rows'].children[0].children[0].textContent,data.accounts[0].name);
 nodes['account-filter'].value='expiring';context.renderDashboardRows();assert.equal(nodes['account-rows'].children.length,1);
 const renew=nodes['account-rows'].children[0].children[4].children[0];renew.onclick();assert.equal(prepared,1);assert.equal(nodes.action.value,'renew');assert.equal(nodes.name.value,'soon');
 context.request=()=>new Promise(resolve=>{finish=resolve;});const pending=context.refreshDashboard();target='remote';context.clearDashboard();finish({output:JSON.stringify(data)});await pending;
 assert.equal(nodes['account-rows'].children.length,0);assert.equal(nodes['dashboard-refresh'].disabled,false);
 console.log('Dashboard filtering, safe text, account shortcuts and stale-target suppression passed.');
}
main().catch(e=>{console.error(e);process.exitCode=1;});
