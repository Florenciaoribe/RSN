# EXAMEN - CONFIGURACION REDES
# Conserva ether3, ether4 y wlan1

# Comprobar que las interfaces no tienen varias IP
:if ([:len [/ip address find where interface=ether1]] > 1) do={ :error "ether1 tiene varias IP" }
:if ([:len [/ip address find where interface=ether2]] > 1) do={ :error "ether2 tiene varias IP" }

# Comprobar que no pertenecen a un bridge activo
:if ([:len [/interface bridge port find where interface=ether1 and disabled=no]] > 0) do={ :error "ether1 pertenece a un bridge activo" }
:if ([:len [/interface bridge port find where interface=ether2 and disabled=no]] > 0) do={ :error "ether2 pertenece a un bridge activo" }

# IP DMZ
:if ([:len [/ip address find where interface=ether1]] = 0) do={
    /ip address add address=192.168.10.1/24 interface=ether1 comment="EXAMEN DMZ"
} else={
    /ip address set [find where interface=ether1] address=192.168.10.1/24
}

# IP LAN
:if ([:len [/ip address find where interface=ether2]] = 0) do={
    /ip address add address=192.168.20.1/24 interface=ether2 comment="EXAMEN LAN"
} else={
    /ip address set [find where interface=ether2] address=192.168.20.1/24
}

# DHCP POOL DMZ
:if ([:len [/ip pool find where name="EXAMEN-DMZ"]] = 0) do={
    /ip pool add name="EXAMEN-DMZ" ranges=192.168.10.100-192.168.10.199
} else={
    /ip pool set [find where name="EXAMEN-DMZ"] ranges=192.168.10.100-192.168.10.199
}

# DHCP POOL LAN
:if ([:len [/ip pool find where name="EXAMEN-LAN"]] = 0) do={
    /ip pool add name="EXAMEN-LAN" ranges=192.168.20.100-192.168.20.199
} else={
    /ip pool set [find where name="EXAMEN-LAN"] ranges=192.168.20.100-192.168.20.199
}

# RED DHCP DMZ
:if ([:len [/ip dhcp-server network find where comment="EXAMEN-DMZ"]] = 0) do={
    /ip dhcp-server network add address=192.168.10.0/24 gateway=192.168.10.1 dns-server=1.1.1.1,8.8.8.8 comment="EXAMEN-DMZ"
} else={
    /ip dhcp-server network set [find where comment="EXAMEN-DMZ"] address=192.168.10.0/24 gateway=192.168.10.1 dns-server=1.1.1.1,8.8.8.8
}

# RED DHCP LAN
:if ([:len [/ip dhcp-server network find where comment="EXAMEN-LAN"]] = 0) do={
    /ip dhcp-server network add address=192.168.20.0/24 gateway=192.168.20.1 dns-server=1.1.1.1,8.8.8.8 comment="EXAMEN-LAN"
} else={
    /ip dhcp-server network set [find where comment="EXAMEN-LAN"] address=192.168.20.0/24 gateway=192.168.20.1 dns-server=1.1.1.1,8.8.8.8
}

# DHCP SERVER DMZ
:if ([:len [/ip dhcp-server find where name="EXAMEN-DMZ"]] = 0) do={
    /ip dhcp-server add name="EXAMEN-DMZ" interface=ether1 address-pool="EXAMEN-DMZ" lease-time=10h30m disabled=no
} else={
    /ip dhcp-server set [find where name="EXAMEN-DMZ"] interface=ether1 address-pool="EXAMEN-DMZ" disabled=no
}

# DHCP SERVER LAN
:if ([:len [/ip dhcp-server find where name="EXAMEN-LAN"]] = 0) do={
    /ip dhcp-server add name="EXAMEN-LAN" interface=ether2 address-pool="EXAMEN-LAN" lease-time=10h30m disabled=no
} else={
    /ip dhcp-server set [find where name="EXAMEN-LAN"] interface=ether2 address-pool="EXAMEN-LAN" disabled=no
}

# BLOQUEAR DMZ HACIA LAN
:if ([:len [/ip firewall filter find where comment="EXAMEN-BLOQUEO-DMZ"]] = 0) do={
    /ip firewall filter add chain=forward action=drop src-address=192.168.10.0/24 dst-address=192.168.20.0/24 comment="EXAMEN-BLOQUEO-DMZ"
} else={
    /ip firewall filter set [find where comment="EXAMEN-BLOQUEO-DMZ"] src-address=192.168.10.0/24 dst-address=192.168.20.0/24
}

# PERMITIR FRONTEND HACIA MARIADB
:if ([:len [/ip firewall filter find where comment="EXAMEN-MARIADB"]] = 0) do={
    /ip firewall filter add chain=forward action=accept connection-state=new protocol=tcp src-address=192.168.10.15 dst-address=192.168.20.15 dst-port=3306 comment="EXAMEN-MARIADB" place-before=[/ip firewall filter find where comment="EXAMEN-BLOQUEO-DMZ"]
} else={
    /ip firewall filter set [find where comment="EXAMEN-MARIADB"] src-address=192.168.10.15 dst-address=192.168.20.15 dst-port=3306
}

# NAT HACIA WIFI
:if ([:len [/ip firewall nat find where chain=srcnat and action=masquerade and out-interface=wlan1]] = 0) do={
    /ip firewall nat add chain=srcnat action=masquerade out-interface=wlan1 comment="EXAMEN-NAT"
}
