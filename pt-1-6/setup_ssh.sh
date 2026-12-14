#!/bin/bash
set -e

SSH_DIR="$HOME/.ssh"
CONFIG_FILE="$SSH_DIR/config"
SSH_CONFIG_SOURCE="./ssh_config_per_connectar.txt"

mkdir -p "$SSH_DIR"
chmod 700 "$SSH_DIR"

# Mover todas las claves .pem a ~/.ssh/ y asignar permisos
for pem in ./*.pem; do
  if [ -f "$pem" ]; then
    mv "$pem" "$SSH_DIR/"
    chmod 400 "$SSH_DIR/$(basename "$pem")"
    echo "Clave movida: $(basename "$pem") -> $SSH_DIR/"
  fi
done

# Añadir configuración SSH sin duplicar
if [ -f "$SSH_CONFIG_SOURCE" ]; then
  if [ ! -f "$CONFIG_FILE" ]; then
    touch "$CONFIG_FILE"
    chmod 600 "$CONFIG_FILE"
  fi

  if grep -q "# pt-1-6 ssh config" "$CONFIG_FILE"; then
    echo "La configuración SSH ya existe en $CONFIG_FILE. No se duplica."
  else
    {
      echo ""
      echo "# pt-1-6 ssh config"
      cat "$SSH_CONFIG_SOURCE"
    } >> "$CONFIG_FILE"
    echo "Configuración SSH añadida a $CONFIG_FILE."
  fi
else
  echo "No se encuentra $SSH_CONFIG_SOURCE. Ejecuta terraform apply primero."
  exit 1
fi

echo "Configuración completada."
