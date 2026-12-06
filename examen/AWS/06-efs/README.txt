COPIAR EN AWS/06-efs JUNTO A main.tf Y montar-efs.sh

No reemplaza recursos ya existentes. Agrega terraform_data.permisos_backend
 y terraform_data.permisos_frontend.

1. unzip -o ~/Baixades/aws-06-efs-permisos.zip -d ~/Baixades/examen/AWS/06-efs
2. cd ~/Baixades/examen/AWS/06-efs
3. tofu fmt && tofu validate && tofu plan
4. Comprobar plan: solo 2 nuevas altas, sin destrucciones ni sustituciones.
5. Tras revision, tofu apply.

La practica documentada usa /efs; se crea un enlace simbolico /efs -> /mnt/efs.
No desmonta ni modifica el EFS ni los mount targets.
