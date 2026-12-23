#!/bin/bash

use_sd_config=0

if [ "$1" = "-u" -o "$1" = "--use-sd-config" ]; then
	use_sd_config=1
fi

echo "LSCamoflash SD-Karten Partitionierungsskript"
[ "$use_sd_config" = "1" ] && echo "Konfigurationsdateien werden von der SD uebernommen, sofern vorhanden."
echo "ACHTUNG: NUR WECHSELMEDIEN WERDEN ANGEZEIGT! ALLE DATEN AUF DEM GEWAEHLTEN DATENTRAEGER WERDEN GELOESCHT!"
echo "ABBRUCH MIT CTRL+C"
sleep 5

# Wechselmedien auflisten
echo "Verfuegbare Wechselmedien:"
lsblk -o NAME,MODEL,SIZE,TYPE | grep "disk"

# Benutzer nach der SD-Karte fragen
read -p "Gib den Geraetenamen deiner SD-Karte ein (z.B. mmcblk0 oder sdb): " disk

# Überpruefen, ob das Geraet existiert
if [[ ! "$disk" =~ ^[a-zA-Z0-9._-]+$ ]] || [ ! -b "/dev/$disk" ]; then
    echo "Fehler: Das Geraet /dev/$disk existiert nicht!"
    exit 1
fi

# Sicherheitspruefung: Ist es ein Wechselmedium? (RM=1, nicht ROTA:
# moderne interne SSDs sind ROTA=0 und wuerden die alte Pruefung faelschlich bestehen)
if [ "$(lsblk -dno TYPE "/dev/$disk" 2>/dev/null)" != "disk" ] || [ "$(lsblk -dno RM "/dev/$disk" 2>/dev/null)" != "1" ]; then
    echo "Fehler: Der gewaehlte Datentraeger ist KEIN Wechselmedium! Abbruch."
    exit 1
fi

# Partitions-Namensschema bestimmen: mmcblk0/nvme (endet auf Ziffer) -> "p"-Trenner,
# sd*/hd*/vd* -> kein Trenner (z.B. sdb -> sdb1, mmcblk0 -> mmcblk0p1)
case "$disk" in
	*[0-9]) part="${disk}p" ;;
	*)      part="${disk}" ;;
esac

# Bereits eingehaengte Geraete nicht veraendern, auch nicht solche mit Systemdateien.
mounts=$(lsblk -nrpo MOUNTPOINTS "/dev/$disk") || exit 1
if [ -n "$mounts" ]; then
	echo "Fehler: Der Datentraeger oder eine seiner Partitionen ist eingehaengt. Abbruch." >&2
	exit 1
fi

sdsize=$(blockdev --getsize64 "/dev/$disk") || exit 1
if [[ ! "$sdsize" =~ ^[0-9]+$ ]] || [ "$sdsize" -lt $((1089 * 1024 * 1024)) ]; then
	echo "Fehler: Der Datentraeger ist zu klein oder seine Groesse nicht lesbar. Abbruch." >&2
	exit 1
fi
# Ein MiB fuer die Ausrichtung am Anfang freihalten, ein GiB fuer Partition 2.
p1mib=$((sdsize / 1024 / 1024 - 1025))

# Mount-Punkte erstellen
mount1=$(mktemp -d) || exit 1
mount2=$(mktemp -d) || { rmdir "$mount1"; exit 1; }
cleanup() {
	if mountpoint -q "$mount2"; then umount "$mount2" || true; fi
	if mountpoint -q "$mount1"; then umount "$mount1" || true; fi
	rmdir "$mount1" "$mount2" 2>/dev/null || true
}
trap cleanup EXIT

if [ "$use_sd_config" = "1" ]; then
	mount "/dev/${part}1" "$mount1" || exit 1
	if ! mount "/dev/${part}2" "$mount2"; then
		umount "$mount1" || true
		exit 1
	fi
	
	for m in $mount1 $mount2; do
		if [ -f "$m/HACK/etc/hack_custom.conf" ]; then
			echo "Kopiere Konfiguration von SD Karte..."
			cp -f "$m/HACK/etc/hack_custom.conf" hack_custom.conf || exit 1
			for config in etc/config/passwd etc/config/shadow var/spool/cron/crontabs/root; do
				if [ -f "$m/HACK/$config" ]; then
					target=${config##*/}
					[ "$target" = root ] && target=crontab
					cp -f "$m/HACK/$config" "$target" || exit 1
				fi
			done
		fi
	done
	
	umount "$mount2" || exit 1
	umount "$mount1" || exit 1
fi

# Automatisch eingehaengte Partitionen vor dem Loeschen erkennen.
mounts=$(lsblk -nrpo MOUNTPOINTS "/dev/$disk") || exit 1
if [ -n "$mounts" ]; then
	echo "Fehler: Der Datentraeger wurde eingehaengt. Abbruch." >&2
	exit 1
fi

# Partitionen loeschen
echo "Loesche vorhandene Partitionen auf /dev/$disk ..."
wipefs --all --force "/dev/$disk" || exit 1

# Partitionierung mit sfdisk (skriptfaehig statt fragiler fdisk-Tastendruck-Sequenz):
#   Partition 1 = p1mib MiB, Partition 2 = Rest, beide Typ 0x0c (W95 FAT32 LBA)
echo "Erstelle neue Partitionen..."
sfdisk --wipe always --wipe-partitions always "/dev/$disk" <<EOF || exit 1
label: dos
size=${p1mib}MiB, type=0c
type=0c
EOF

# Kernel die neue Partitionstabelle einlesen lassen und pruefen, dass beide da sind
sync
partprobe "/dev/$disk" || exit 1
udevadm settle || exit 1
sleep 2
if [ ! -b /dev/${part}1 ] || [ ! -b /dev/${part}2 ]; then
	echo "Fehler: /dev/${part}1 bzw. /dev/${part}2 wurde nicht angelegt (Partitionstabelle nicht neu eingelesen). Abbruch." >&2
	exit 1
fi

# Vor dem Formatieren aushaengen (falls der Desktop automatisch gemountet hat)
udevadm settle || exit 1
for partition in "/dev/${part}1" "/dev/${part}2"; do
	if [ "$(lsblk -dnro PKNAME "$partition")" != "$disk" ]; then
		echo "Fehler: $partition gehoert nicht zum gewaehlten Datentraeger. Abbruch." >&2
		exit 1
	fi
done
p1_actual=$(blockdev --getsize64 "/dev/${part}1") || exit 1
p2_actual=$(blockdev --getsize64 "/dev/${part}2") || exit 1
if [ "$p1_actual" -ne $((p1mib * 1024 * 1024)) ] || [ "$p2_actual" -lt $((1024 * 1024 * 1024)) ]; then
	echo "Fehler: Die erkannten Partitionsgroessen entsprechen nicht der neuen Aufteilung. Abbruch." >&2
	exit 1
fi
mounts=$(lsblk -nrpo MOUNTPOINTS "/dev/$disk") || exit 1
if [ -n "$mounts" ]; then
	echo "Fehler: Eine Partition wurde automatisch eingehaengt. Abbruch." >&2
	exit 1
fi

# Partitionen formatieren
echo "Formatiere Partitionen als FAT32..."
mkfs.vfat -F32 "/dev/${part}1" || exit 1
mkfs.vfat -F32 "/dev/${part}2" || exit 1

# Partitionen mounten
mount "/dev/${part}1" "$mount1" || exit 1
mount "/dev/${part}2" "$mount2" || exit 1

# Dateien kopieren
echo "Kopiere Dateien auf die erste Partition..."
cp -r ./mmcblk0p1/* "$mount1"/ || exit 1

echo "Kopiere Dateien auf die zweite Partition..."
cp -r ./mmcblk0p2/* "$mount2"/ || exit 1

echo "Kopiere Konfigurationsdateien, sofern vorhanden..."
[ -f "./hack_custom.conf" ] && cp -f ./hack_custom.conf "$mount2/HACK/etc"
[ -f "./mmcblk0p2/HACK/etc/passwd" ] && cp -f ./mmcblk0p2/HACK/etc/passwd "$mount1/"
[ -f "./mmcblk0p2/HACK/etc/shadow" ] && cp -f ./mmcblk0p2/HACK/etc/shadow "$mount1/"
[ -f "./passwd" ] && cp -f ./passwd "$mount1/" && cp -f ./passwd "$mount2/HACK/etc/config"
[ -f "./shadow" ] && cp -f ./shadow "$mount1/" && cp -f ./shadow "$mount2/HACK/etc/config"
[ -f "./crontab" ] && cp -f ./crontab "$mount2/HACK/var/spool/cron/crontabs/root"

echo "Synchronisiere Dateisysteme..."
sync
echo "Dateisysteme unmounten..."
# Unmounten
umount "$mount1"
umount "$mount2"

# Mount-Punkte bereinigen
rmdir "$mount1" "$mount2"

echo "Partitionierung und Datenkopie abgeschlossen!"
