from pathlib import Path
import ipaddress, json, os, re, secrets, shlex, getpass

def pedir(msg, default=None):
  while True:
    x=input(f"{msg}{' ['+str(default)+']' if default is not None else ''}: ").strip()
    v=x or (str(default) if default is not None else '')
    if v: return v
    print('Este campo es obligatorio.')
def check_ip_interface(v): return ipaddress.IPv4Interface(v)
def check_ip(v): return ipaddress.IPv4Address(v)
print('=== PROXMOX - configuracion del examen (NO despliega) ===')
node=pedir('Nombre del nodo Proxmox (hostname)')
tmpl=pedir('Plantilla exacta (ej. local:vztmpl/ubuntu-26.04-standard_26.04-1_amd64.tar.zst)')
storage=pedir('Storage LXC (ej. local-lvm)')
key=Path(pedir('Ruta de clave publica SSH, .pub')).expanduser().resolve()
if not key.is_file() or not key.read_text().startswith(('ssh-ed25519 ', 'ssh-rsa ', 'ecdsa-sha2-')): raise SystemExit('ERROR: se requiere una clave publica SSH valida')
priv=Path(pedir('Ruta de clave privada SSH correspondiente')).expanduser().resolve()
if not priv.is_file(): raise SystemExit('ERROR: no existe la clave privada SSH')
c1=int(pedir('CTID frontend (debe estar libre)'));c2=int(pedir('CTID backend (debe estar libre)'))
if c1 == c2 or min(c1,c2)<100 or max(c1,c2)>999999: raise SystemExit('CTID repetidos o fuera de rango')
fbr=pedir('Bridge frontend/DMZ (ej. vmbr2)'); bbr=pedir('Bridge backend/LAN (ej. vmbr3)')
if fbr == bbr: raise SystemExit('Frontend y backend deben utilizar bridges diferentes en esta practica')
fip=pedir('IP/prefijo frontend, ej. 192.168.10.8/24'); bip=pedir('IP/prefijo backend, ej. 192.168.20.8/24')
fgw=pedir('Gateway DMZ, ej. 192.168.10.1'); bgw=pedir('Gateway LAN, ej. 192.168.20.1')
fiface=check_ip_interface(fip); biface=check_ip_interface(bip)
if not (check_ip(fgw) in fiface.network and check_ip(bgw) in biface.network): raise SystemExit('Gateway fuera de la red')
if fiface.network.overlaps(biface.network): raise SystemExit('Las redes DMZ y LAN deben ser distintas')
if fiface.ip == check_ip(fgw) or biface.ip == check_ip(bgw): raise SystemExit('Una IP de LXC coincide con el gateway')
web=pedir('Directorio web de la empresa', 'empresa')
if not re.fullmatch(r'[A-Za-z0-9_-]+', web):raise SystemExit('Directorio web invalido')
ssl_name=pedir('Nombre HTTPS (lo pondras en /etc/hosts de Ubuntu)', 'arboles.examen.test').lower()
if len(ssl_name)>253 or not all(re.fullmatch(r'[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?', item) for item in ssl_name.split('.')) or '.' not in ssl_name:
 raise SystemExit('Nombre HTTPS invalido. Ejemplo: arboles.examen.test')
fn=pedir('Hostname frontend', 'examen-front');bn=pedir('Hostname backend', 'examen-back')
if not all(re.fullmatch(r'[A-Za-z0-9-]+',n) for n in (fn,bn)): raise SystemExit('Hostname invalido')
url=pedir('URL API Proxmox, ej. https://IP:8006/api2/json')
if not re.fullmatch(r'https://[^\s]+:8006/api2/json',url): raise SystemExit('URL API invalida')
tid=pedir('Token ID API Proxmox (ej. usuario@pam!examen)')
tsec=getpass.getpass('Token SECRET de API: ')
if not tsec:raise SystemExit('Se requiere token secret')
insecure=pedir('¿Certificado TLS autofirmado? (si/no)', 'no').lower() in ('si','s','yes','y')
values={'pve_tls_insecure': insecure,'pve_node':node,'container_template':tmpl,'storage':storage,'ssh_public_key_path':str(key),'frontend_ctid':c1,'backend_ctid':c2,'frontend_hostname':fn,'backend_hostname':bn,'frontend_bridge':fbr,'backend_bridge':bbr,'frontend_cidr':fip,'backend_cidr':bip,'frontend_gateway':fgw,'backend_gateway':bgw,'web_dir':web,'ssl_name':ssl_name}
Path('examen.auto.tfvars.json').write_text(json.dumps(values,indent=2,ensure_ascii=False)+'\n')
localenv='\n'.join(f'export {k}={shlex.quote(v)}' for k,v in [('PM_API_URL',url),('PM_API_TOKEN_ID',tid),('PM_API_TOKEN_SECRET',tsec),('SSH_PRIVATE_KEY',str(priv))])+'\n'
p=Path('.local.env'); p.write_text(localenv);p.chmod(0o600)
p=Path('.db-secret.env')
if not p.exists():
 p.write_text('export PAI_DB_PASSWORD='+shlex.quote(secrets.token_hex(18))+'\n');p.chmod(0o600)
print('OK. Se han creado examen.auto.tfvars.json, .local.env y .db-secret.env. NO se ha desplegado nada.')
print('Revisa los valores. Guarda estos ficheros fuera de GitHub.')
