# Salt Master Contenerizado

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="/social/docker-salt-master-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="/social/docker-salt-master-banner-light.svg">
    <img alt="Salt Master: cada grano en su sitio, desde un solo contenedor" src="/social/docker-salt-master-banner-light.svg">
  </picture>
</p>

<p align="center">
  <a href="https://docs.saltproject.io/en/3008/topics/releases/3008.7.html"><img alt="Salt Project" src="https://img.shields.io/badge/salt-3008.7%20lts-57BCAD.svg?logo=SaltProject"/></a>
  <a href="https://gallery.ecr.aws/ubuntu/ubuntu"><img alt="Ubuntu Image" src="https://img.shields.io/badge/ubuntu-resolute--20261123-E95420.svg?logo=Ubuntu"/></a>
  <a href="https://hub.docker.com/repository/docker/cdalvaro/docker-salt-master/tags"><img alt="Docker Image Size" src="https://img.shields.io/docker/image-size/cdalvaro/docker-salt-master/latest?logo=docker&color=2496ED"/></a>
  <a href="https://github.com/users/cdalvaro/packages/container/package/docker-salt-master"><img alt="Architecture AMD64" src="https://img.shields.io/badge/arch-amd64-inactive.svg"/></a>
  <a href="https://github.com/users/cdalvaro/packages/container/package/docker-salt-master"><img alt="Architecture ARM64" src="https://img.shields.io/badge/arch-arm64-inactive.svg"/></a>
</p>

Otros idiomas: [🇺🇸 English](/docs/en-US/README.md)

Imagen de contenedor para ejecutar un master de [Salt Project](https://saltproject.io) en Docker o en cualquier otro runtime compatible con OCI.

`salt-master` está instalado dentro de la imagen utilizando los repositorios del proyecto Salt para Ubuntu, tal y como se indica en la [documentación oficial](https://docs.saltproject.io/salt/install-guide/en/latest/topics/install-by-operating-system/linux-deb.html).

Para otros métodos de instalación de `salt-master`, por favor consulta la [guía de instalación de Salt](https://docs.saltproject.io/salt/install-guide/en/latest/index.html).

## 🐳 Instalación

### Registros de Contenedores

#### Recomendado

Todas las imágenes están disponibles en el [Registro de Contenedores de GitHub](https://github.com/cdalvaro/docker-salt-master/pkgs/container/docker-salt-master) y es el método recomendado para la instalación.

```sh
docker pull ghcr.io/cdalvaro/docker-salt-master:3008.7_21
```

También puedes obtener la imagen `latest`, que se construye a partir del repositorio `HEAD`.

```sh
docker pull ghcr.io/cdalvaro/docker-salt-master:latest
```

#### Otros Registros

Estas imágenes están también disponibles en:

- [AWS ECR](https://gallery.ecr.aws/cdalvaro/docker-salt-master): `public.ecr.aws/cdalvaro/docker-salt-master`
- [Docker Registry](https://hub.docker.com/r/cdalvaro/docker-salt-master): `docker.io/cdalvaro/docker-salt-master`
- [Quay.io](https://quay.io/repository/cdalvaro/docker-salt-master): `quay.io/cdalvaro/docker-salt-master`

#### Soporte de Largo Plazo

La versión LTS (Long Term Support) actual de Salt también está disponible mediante la etiqueta de versión explícita.

```sh
docker pull ghcr.io/cdalvaro/docker-salt-master:3008.7_21
```

También existe una etiqueta específica que sigue la última versión LTS: `ghcr.io/cdalvaro/docker-salt-master:lts`

> [!NOTE]
> Las etiquetas `sts` y `3007.x` siguen disponibles, pero ya no se actualizan. El
> [soporte de Salt 3007](https://docs.saltproject.io/salt/install-guide/en/latest/topics/salt-version-support-lifecycle.html)
> terminó en junio de 2026.

#### Tags Disponibles

- `latest`
- `3008.7_21`, `lts`

Todas las versiones tienen su compañera con SaltGUI:

- `latest-gui`
- `3008.7_21-gui`, `lts-gui`

### Construir Desde la Fuente

Alternativamente, puedes construir la imagen localmente utilizando el comando `make`:

```sh
make release
```

## 🚀 Inicio Rápido

La manera más rápida de empezar es utilizando [docker compose](https://docs.docker.com/compose/).

```sh
wget https://raw.githubusercontent.com/cdalvaro/docker-salt-master/master/compose.yml
```

A continuación, inicia el contenedor `docker-salt-master` con el archivo `compose.yml` ejecutando:

```sh
docker compose up --detach
```

O también, puedes lanzar manualmente el contenedor `docker-salt-master` de esta manera:

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

## ⚙️ Configuración

### Personalización

Esta imagen construye su propio archivo de configuración `master.yml` para configurar `salt-master` y garantizar su correcto funcionamiento dentro del contenedor. Sin embargo, puedes ajustar otros parámetros de configuración para adaptarlos a tus necesidades añadiendo tus archivos de configuración dentro de un directorio `config/` y montándolo en `/home/salt/data/config/`.

Por ejemplo, puedes personalizar un [Reactor](https://docs.saltproject.io/en/latest/topics/reactor/index.html) añadiendo un archivo `reactor.conf` a `config/`:

```sls
# config/reactor.conf
reactor:                                          # Master config section "reactor"
  - 'salt/minion/*/start':                        # Match tag "salt/minion/*/start"
    - /home/salt/data/config/reactor/start.sls    # Things to do when a minion starts
```

A continuación, debes añadir el archivo `start.sls` a tu directorio `config/reactor/`:

```sls
# config/reactor/start.sls
highstate_run:
  local.state.apply:
    - tgt: {{ data['id'] }}
```

Por último, ejecuta tu instancia `docker-salt-master` montando los directorios requeridos:

```sh
docker run --name salt_master -d \
    --publish 4505:4505 --publish 4506:4506 \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Esta imagen incorpora soporte para reiniciar automáticamente `salt-master` cuando cambian los archivos de configuración. Esta opción está deshabilitada por defecto, pero puede habilitarse estableciendo la variable de entorno `SALT_RESTART_MASTER_ON_CONFIG_CHANGE` a `True`.

Los cambios se detectan al momento mediante inotify y, además, los archivos de configuración se comprueban cada 30 segundos. Así se detectan también los cambios que inotify no notifica: un directorio de configuración detrás de un enlace simbólico que se sustituye (como hacen [git-sync](https://github.com/kubernetes/git-sync) o los ConfigMaps de Kubernetes) o un sistema de archivos en red (NFS, CephFS) modificado desde otro equipo. `salt-master` solo se reinicia cuando cambia el contenido de los archivos de configuración.

### Estados Personalizados

Para configurar `salt-master` con tus propios estados personalizados, debes montar el volumen `/home/salt/data/srv/` en tu directorio `roots`.

### Claves de Minions

Las claves de los minions pueden añadirse automáticamente al inicio de `docker-salt-master` montando el volumen `/home/salt/data/keys` y copiando las claves de los minions dentro del directorio `keys/minions/`.

**Nota**: Es _recomendable montar este directorio en un volumen con nombre o en un directorio del host_. De esta manera, puedes gestionar tus claves fuera del contenedor y evitar perderlas cuando el contenedor sea eliminado.

```sh
mkdir -p keys/minions
rsync root@minion1:/etc/salt/pki/minion/minion.pub keys/minions/minion1

docker run --name salt_master -d \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

También se puede configurar `docker-salt-master` para aceptar automáticamente minions que cumplan ciertos _grains_. Para ello, añade el archivo `autosign_grains.conf` a tu directorio `config`:

```sls
# config/autosign_grains.conf
autosign_grains_dir: /home/salt/data/srv/autosign_grains
```

Después, dentro de `roots/autosign_grains` puedes añadir un archivo con el nombre del _grain_ que quieres que coincida y rellenarlo con el contenido a coincidir. Por ejemplo, si quieres aceptar automáticamente minions que pertenezcan a dominios específicos, debes añadir el archivo `domain` con los dominios que quieres permitir:

```sls
# roots/autosign_grains/domain
cdalvaro.io
cdalvaro.com
```

Tendrás que configurar el minion para enviar los _grains_ específicos al master en el archivo de configuración del minion:

```sls
# minion: /etc/salt/minion.d/autosign_grains.conf
autosign_grains:
  - domain
```

Más información en:
[Salt Project - Auto accept Minions From Grains](https://docs.saltproject.io/en/latest/topics/tutorials/autoaccept_grains.html)

### Claves de Master Firmadas

Es posible utilizar claves firmadas con `salt-master` estableciendo la variable de entorno `SALT_MASTER_SIGN_PUBKEY` a `True`.

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_LOG_LEVEL=info' \
    --env 'SALT_MASTER_SIGN_PUBKEY=True' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

El contenedor creará la clave `master_sign` y su firma. Para más información sobre cómo configurar el servicio del minion para aceptar estas claves consultar la [documentación oficial](https://docs.saltproject.io/en/latest/topics/tutorials/multimaster_pki.html#prepping-the-minion-to-verify-received-public-keys).

Además, se pueden generar nuevas claves firmadas para la clave master existente
ejecutando el siguiente comando:

```sh
docker run --name salt_master -it --rm \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest \
    app:gen-signed-keys
```

Las nuevas claves estarán disponibles dentro del directorio: `keys/generated/master_sign.XXXXX`.
Donde `XXXXX` es un código generado aleatoriamente para evitar colisiones con
claves que se hubiesen creado previamente.

Puedes elegir el nombre del directorio con `app:gen-signed-keys <key_name>`. Si ya existe, el comando falla sin
modificarlo.

Si el contenedor ya está en marcha, usa `docker exec`:

```sh
docker exec salt_master /sbin/entrypoint.sh app:gen-signed-keys my_new_keys
```

#### Trabajando con _Secrets_

> [!IMPORTANT]
> **Cambio introducido en 3008.0 — léelo si usas _secrets_.**
>
> Hasta Salt 3007, las claves del master proporcionadas vía _secrets_ se
> **enlazaban simbólicamente** al directorio de claves, por lo que el material
> privado nunca salía de `/run/secrets` aunque se montase el volumen completo
> de claves.
>
> Salt 3008.0 cambió la forma en que el master carga sus claves: el nuevo
> _driver_ de caché `localfs_key` **rechaza las claves enlazadas
> simbólicamente**. Para mantener la compatibilidad, las claves de _secrets_
> ahora se **copian** al directorio de claves (`/home/salt/data/keys`) como
> ficheros regulares.
>
> **Consecuencia:** si proporcionas las claves vía _secrets_ **y además**
> haces _bind-mount_ del volumen completo de claves
> (`/home/salt/data/keys`), la clave privada del master se **copiará a ese
> volumen persistente** y queda más expuesta que antes. Para mantener el
> material privado fuera del almacenamiento persistente, cuando uses _secrets_
> se **recomienda NO montar el volumen completo de claves**. Monta solo los
> subdirectorios de claves de minions que realmente necesites persistir —
> normalmente solo los minions aceptados:
>
> - `/home/salt/data/keys/minions` — claves de minions aceptados (lo habitual)
> - `/home/salt/data/keys/minions_rejected` — claves de minions rechazados (opcional)
> - `/home/salt/data/keys/minions_pre`, `minions_denied`, `minions_autosign` — opcionales
>
> Son directorios montados (no enlaces simbólicos), por lo que Salt 3008.0 los
> acepta mientras las claves del master permanecen en la capa efímera del
> contenedor, recreadas desde los _secrets_ en cada arranque.
>
> **Migración / red de seguridad:** al actualizar, cualquier clave del master
> **enlazada simbólicamente** se reemplaza automáticamente por una copia del
> _secret_. Si una clave del master ya está presente como **fichero regular**
> (p. ej. montaste el volumen completo de claves), no se sobrescribe: se
> valida frente al _secret_ y, si no coincide, se registra un `WARN` — la
> clave en disco prevalece y el _secret_ se ignora.

Las claves del master pueden ser proporcionadas a través de _secrets_ de Docker. Para hacerlo, debes establecer la siguiente variable de entorno:

- `SALT_MASTER_KEY_FILE`: Ruta al par de claves del master {pem,pub} sin sufijos.

Adicionalmente, puedes proporcionar el par de claves de firma del master:

- `SALT_MASTER_SIGN_KEY_FILE`: Ruta al par de claves firmadas {pem,pub} sin sufijos.
- `SALT_MASTER_PUBKEY_SIGNATURE_FILE`: Ruta al archivo de la clave pública de `salt-master` con la firma pre-calculada.

A continuación un ejemplo completo de `compose.yml` con estas variables y el uso de _secrets_:

```yml
services:
  salt-master:
    image: ghcr.io/cdalvaro/docker-salt-master:latest
    ports:
      - "4505:4505"
      - "4506:4506"
    volumes:
      - ./config:/home/salt/data/config
    secrets:
      - source: salt-master-pem-key
        target: master.pem
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0400
      - source: salt-master-pub-key
        target: master.pub
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0644
      - source: salt-master-sign-priv-key
        target: master_sign.pem
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0400
      - source: salt-master-sign-pub-key
        target: master_sign.pub
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0644
      - source: salt-master-signature
        target: master_pubkey_signature
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0644
    environment:
      SALT_MASTER_SIGN_PUBKEY: "True"
      SALT_MASTER_KEY_FILE: /run/secrets/master
      SALT_MASTER_SIGN_KEY_FILE: /run/secrets/master_sign
      SALT_MASTER_PUBKEY_SIGNATURE_FILE: /run/secrets/master_pubkey_signature

secrets:
  salt-master-pem-key:
    file: keys/master.pem
  salt-master-pub-key:
    file: keys/master.pub
  salt-master-sign-priv-key:
    file: keys/master_sign.pem
  salt-master-sign-pub-key:
    file: keys/master_sign.pub
  salt-master-signature:
    file: keys/master_pubkey_signature
```

Observa que el ejemplo anterior intencionadamente **no** monta el volumen
completo de claves. Para persistir las claves de minions aceptados entre
recreaciones del contenedor manteniendo la clave privada del master fuera del
almacenamiento persistente, monta solo el subdirectorio de minions:

```yml
volumes:
  - ./config:/home/salt/data/config
  - ./keys/minions:/home/salt/data/keys/minions
```

### Salt API

El servicio `salt-api` puede habilitarse estableciendo la variable de entorno `SALT_API_ENABLED` a `True`.

Un certificado SSL autofirmado se generará automáticamente y la siguiente configuración se añadirá al archivo de configuración del master:

```yml
rest_cherrypy:
  port: 8000
  ssl_crt: /etc/pki/tls/certs/localhost.crt
  ssl_key: /etc/pki/tls/certs/localhost.key
```

El certificado se emite para el nombre (o la dirección IP) indicado en `SALT_API_CERT_CN`, por defecto `localhost`, que
es también el nombre de los ficheros. Se genera uno nuevo cada vez que se crea el contenedor. Para conservarlo, monta un
directorio en `/etc/pki/tls/certs`.

Para usar tu propio certificado, coloca `<SALT_API_CERT_CN>.crt` y `<SALT_API_CERT_CN>.key` en ese directorio. Los
ficheros existentes nunca se modifican, así que asegúrate de que el usuario `salt` (`PUID`) puede leerlos.

El contenedor expone el puerto `8000` por defecto, aunque puedes asociar este puerto a cualquier otro puerto que desees en tu comando `docker run`:

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 --publish 8000:8000 \
    --env 'SALT_API_ENABLED=True' \
    --env 'SALT_API_USER_PASS=4wesome-Pass0rd' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Si eliges usar el archivo [compose.yml](/compose.yml) para gestionar tu instancia `salt-master`, descomenta la configuración de `salt-api` para habilitar y configurar el servicio.

Por defecto, se crea el usuario `salt_api` para este servicio, y puedes establecer su contraseña estableciendo la variable de entorno `SALT_API_USER_PASS`. También puedes cambiar el _username_ de `salt-api` estableciendo `SALT_API_USER`.

Sin embargo, es posible deshabilitar este usuario estableciendo explícitamente esta variable a una cadena vacía: `SALT_API_USER=''` si vas a usar un servidor `LDAP`, por ejemplo.

Como medida de seguridad, si `SALT_API_ENABLED` se establece a `True` y no deshabilitas `SALT_API_USER`, se requerirá establecer la variable `SALT_API_USER_PASS`. De lo contrario, el proceso de configuración fallará y tu contenedor no arrancará.

También se da la opción de establecer la variable de entorno `SALT_API_USER_PASS_FILE` para proporcionar la contraseña a través de un archivo. Esto es útil cuando se usan _secrets_ de Docker. Más información sobre cómo configurar secretos está disponible en la sección [_Trabajando con secrets_](#trabajando-con-secrets).

Con todo esto configurado, podrás proporcionar tu propia configuración personalizada para `salt-api` creando el archivo `salt-api.conf` dentro de tu directorio `config`.

#### Autenticación Externa

Este es un ejemplo de configuración de `salt-api` para autenticar usuarios externos via `pam`:

```yml
external_auth:
  pam:
    salt_api:
      - .*
      - "@runner"
      - "@wheel"
      - "@jobs"
```

Este ejemplo lo permite todo. Da a cada usuario sólo las funciones que necesite, sobre todo si el
[minion integrado](#salt-minion) está habilitado.

> [!NOTE]
> El usuario `salt` puede leer `/etc/shadow`, porque la autenticación con `pam` lo necesita. Cualquier código que
> ejecute el master, como los _runners_ o los módulos propios, puede leer el hash de la contraseña del usuario de
> `salt-api`, así que elige una contraseña robusta y no la reutilices.

También puedes añadir diferentes tipos de autenticación, como `ldap` o `mysql`. O añadir grupos específicos de usuarios a diferentes roles, indicando el nombre del grupo seguido de `%`. Por ejemplo, para autenticar a los usuarios `admins`:

```yml
external_auth:
  ldap:
    admins%:
      - .*
      - "@runner"
      - "@wheel"
      - "@jobs"
```

#### Configuración LDAP

Para autenticar usuarios via LDAP hay que configurar el acceso al servidor LDAP. El siguiente ejemplo muestra cómo autenticar inicios de sesión a la API de Salt con un servidor LDAP. Luego, define la configuración de grupos para búsquedas de `external_auth` (buscando los usuarios que pertenecen al grupo habilitado vía `memberOf`):

```yml
auth.ldap.uri: ldaps://server.example.com # URI del servidor LDAP
auth.ldap.basedn: "dc=server,dc=example,dc=com" # Búsqueda base DN
auth.ldap.binddn: "uid={{ username }},dc=server,dc=example,dc=com" # El DN para autenticarse (el nombre de usuario se sustituye con la información de autenticación de la API)
auth.ldap.accountattributename: "uid" # El tipo de atributo de la cuenta de usuario
auth.ldap.groupou: "" # Si no hay grupo, debe establecerse a vacío
auth.ldap.groupclass: "person" # La clase objeto a buscar cuando se comprueba la pertenencia al grupo
auth.ldap.groupattribute: "memberOf" # El atributo del objeto a buscar cuando se comprueba la membresía al grupo
```

Además (desde `v3006`) [es necesario habilitar](https://docs.saltproject.io/en/latest/topics/netapi/netapi-enable-clients.html) una o más interfaces de clientes para permitir la conexión:

```yml
netapi_enable_clients:
  - local
```

En el enlace: [External Authentication System (eAuth)](https://docs.saltproject.io/en/latest/topics/eauth/index.html#acl-eauth) hay más información disponible sobre cómo configurar `salt-api` para autenticar usuarios externos.

Ahora tienes tu imagen `docker-salt-master` lista para aceptar autenticaciones externas y conectar herramientas externas como [`saltstack/pepper`](https://github.com/saltstack/pepper).

#### Salt Pepper

El script `pepper` permite a los usuarios ejecutar comandos Salt desde ordenadores externos a los que ejecutan los demonios `salt-master` o `salt-minion` como si estuvieran ejecutando Salt localmente.

##### Instalación

```sh
pip3 install salt-pepper
```

##### Configuración

A continuación, configura `pepper` rellenando tu archivo `~/.pepperrc` con tus credenciales de `salt-api`:

```conf
[main]
SALTAPI_URL=https://your.salt-master.hostname:8000/
SALTAPI_USER=salt_api
SALTAPI_PASS=4wesome-Pass0rd
SALTAPI_EAUTH=pam
```

##### Uso

Empieza ejecutando estados de Salt con `pepper`:

```sh
pepper '*' test.ping
```

### Salt Minion

Esta imagen contiene soporte para ejecutar un servicio `salt-minion` integrado.
Puedes habilitarlo estableciendo la variable de entorno `SALT_MINION_ENABLED` a `True`.

El `salt-minion` será aceptado automáticamente por el master.
Y las claves se configurarán automáticamente, incluso si `SALT_MASTER_SIGN_PUBKEY=True`.

> [!IMPORTANT]
> `salt-master` se ejecuta con el usuario `salt`, pero este minion se ejecuta como `root` dentro del contenedor.
> Cualquiera que pueda enviarle órdenes, incluidos los usuarios de `salt-api` que lo tengan permitido en
> [`external_auth`](#autenticación-externa), puede ejecutarlas ahí como `root`. Habilítalo sólo si lo necesitas.

Sin embargo, las claves del minion pueden proporcionarse a través de _secrets_ de Docker.
Para hacerlo, debes establecer la variable de entorno `SALT_MINION_KEY_FILE`,
apuntando a la ruta dentro del contenedor de los archivos del par de claves del minion {pem,pub} sin extensiones.

Las claves del minion se almacenarán en el directorio `keys/SALT_MINION_ID/`.
Las claves proporcionadas mediante _secrets_ se **copian** en ese directorio. Si quieres que la clave privada no acabe en
un almacenamiento persistente, no montes el volumen de claves completo: monta sólo los subdirectorios que necesites,
como `keys/minions`.
Si el directorio ya contiene unas claves distintas, se usarán esas y se registrará un `WARN`.

Este minion puede configurarse de la misma manera que el master.
Puedes añadir tus archivos de configuración personalizados dentro de un directorio `minion_config/`
y montarlo en `/home/salt/data/minion_config/`.

El id por defecto del minion es `builtin.minion`.
Pero puedes cambiarlo estableciendo la variable de entorno `SALT_MINION_ID`.

El id no puede ser el nombre de un archivo o directorio que el master guarda en `keys/`, como `minions`, `ssh`,
`generated` o `master.pem`. El contenedor no arranca con uno de esos.

El nivel de los logs del minion es el mismo que el del master,
y puedes establecerlos usando las variables de entorno `SALT_LOG_LEVEL` y `SALT_LEVEL_LOGFILE`.

Aquí tienes un ejemplo de cómo ejecutar un `salt-master` con un `salt-minion` integrado:

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_MINION_ENABLED=True' \
    --env 'SALT_MINION_ID=control-minion' \
    --env 'SALT_MASTER_SIGN_PUBKEY=True' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    --volume $(pwd)/minion_config/:/home/salt/data/minion_config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

### Salt SSH

Esta imagen incluye [`salt-ssh`](https://docs.saltproject.io/en/latest/topics/ssh/index.html), para ejecutar comandos
y estados de Salt en hosts a través de SSH, sin instalar `salt-minion` en ellos. Los hosts de destino sólo necesitan un
servidor SSH y `python3` (y `sudo` sin contraseña si usas `sudo: True`).

Añade tus hosts al [archivo `roster`](https://docs.saltproject.io/en/latest/topics/ssh/roster.html), dentro de un directorio `salt-ssh/`:

```yml
# salt-ssh/roster
web1:
  host: 192.168.1.10
  user: root

db1:
  host: db1.example.com
  user: deploy
  sudo: True
```

Monta este directorio en `/home/salt/data/salt-ssh/` (puedes cambiar esta ruta con `SALT_SSH_DIR`):

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    --volume $(pwd)/salt-ssh/:/home/salt/data/salt-ssh/:ro \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

La primera vez, despliega la clave de `salt-ssh` en cada host. Te pedirá una vez la contraseña del host
(`-i` acepta la clave del host):

```sh
docker exec -it --user salt salt_master salt-ssh -i --key-deploy --askpass web1 test.ping
```

Así, se confía en la clave del host de esta primera conexión sin verificarla. Para evitarlo, añade antes las claves
verificadas de los hosts a `known_hosts` (ver [Claves de Host](#claves-de-host)) y ejecuta este comando sin `-i`, o
añade `keys/ssh/salt-ssh.rsa.pub` a tus hosts por otros medios (`salt-ssh` la crea la primera vez que se ejecuta).

A partir de ese momento, `salt-ssh` se autentica con su clave:

```sh
docker exec --user salt salt_master salt-ssh '*' test.ping
docker exec --user salt salt_master salt-ssh web1 state.apply
```

> [!IMPORTANT]
> Ejecuta siempre `salt-ssh` como el usuario `salt` (`docker exec --user salt`), para que los archivos que crea
> pertenezcan a `salt`. Su clave (`salt-ssh.rsa`) y las claves de los hosts conocidos (`known_hosts`) se guardan en
> `keys/ssh/`: mantén este directorio en un volumen para reutilizarlas cuando se recree el contenedor.

Los logs de `salt-ssh` se escriben en `logs/salt/ssh`.

#### Configuración de Salt SSH

`salt-ssh` lee la configuración de `salt-master`, así que puedes configurarlo con un archivo `ssh.conf` dentro de tu
directorio `config/` (ver [Personalización](#personalización)). Por ejemplo, para establecer valores por defecto en
todos los hosts:

```yml
# config/ssh.conf
roster_defaults:
  user: deploy
  sudo: True
```

Todas las opciones están en la
[referencia de configuración del master](https://docs.saltproject.io/en/latest/ref/configuration/master.html#salt-ssh-configuration).
No sobrescribas `roster_file` ni `rosters`: establece `SALT_SSH_DIR` para cambiar su ubicación.

#### Claves de Host

`salt-ssh` comprueba las claves de los hosts de destino con `keys/ssh/known_hosts`, así que la primera conexión con un
host falla con `The host key needs to be accepted`. Ejecuta `salt-ssh` una vez con `-i` (`--ignore-host-keys`) para
aceptar su clave y guardarla:

```sh
docker exec --user salt salt_master salt-ssh -i web1 test.ping
```

Para verificar la clave del host en lugar de confiar en la primera conexión, añádela antes a `known_hosts`: escanea el
`host` del roster y comprueba que sus huellas coinciden con las que obtengas del host por un canal de confianza:

```sh
ssh-keyscan 192.168.1.10 > web1.keys
ssh-keygen -lf web1.keys                # Añade las claves solo si estas huellas coinciden
cat web1.keys >> keys/ssh/known_hosts
```

> [!WARNING]
> `-i`, `--key-deploy` y las entradas del roster que solo usan contraseña (`priv: null`) aceptan claves de hosts nuevos
> sin comprobarlas, y `-i` también acepta claves que han cambiado. Usa `-i` solo para la primera conexión con un host.

Para guardar `known_hosts` en otro sitio, establece `UserKnownHostsFile` en `ssh_options` (las entradas del roster con
su propio `ssh_options` sustituyen esta lista). Por ejemplo, junto a tu roster:

```yml
# config/ssh.conf
ssh_options:
  - UserKnownHostsFile=/home/salt/data/salt-ssh/known_hosts
```

#### Claves Privadas desde _Secrets_ de Docker

En lugar de la clave generada, puedes indicar la clave privada de un host con la opción `priv` del roster
(o de `roster_defaults`, para todos los hosts). Por ejemplo, con un _secret_ de Docker:

```yml
# salt-ssh/roster
web1:
  host: 192.168.1.10
  user: root
  priv: /run/secrets/salt-ssh-key
```

```yml
# compose.yml
services:
  salt-master:
    image: ghcr.io/cdalvaro/docker-salt-master:latest
    secrets:
      - source: salt-ssh-key
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0600

secrets:
  salt-ssh-key:
    file: ./secrets/salt-ssh-key
```

Docker Compose monta la clave con el mismo propietario y los mismos permisos que tiene en el host, así que debe
pertenecer al usuario `salt` (`uid` `1000`, o el indicado en `PUID`) y tener permisos `600`. Añade antes su clave
pública al archivo `authorized_keys` de tus hosts.

Si despliegas el servicio con Docker Swarm (`docker stack deploy`), puedes usar el formato de _sintaxis completa_ de
secretos para establecer su `uid`, `gid` y `modo` dentro del contenedor. Con `docker compose up` y secretos mediante
el sistema de ficheros, estas opciones se ignoran; así que hay que establecer los permisos correctos en el host.

#### Usar salt-ssh desde Salt API

Para ejecutar `salt-ssh` a través de [`salt-api`](#salt-api), habilita su cliente `ssh`:

```yml
# config/salt-api.conf
netapi_enable_clients:
  - local
  - ssh
```

Las peticiones usan el roster principal, o un roster de `salt-ssh/roster.d/` indicado con `roster_file`.
Por ejemplo, para ejecutar `test.ping` en todos los hosts de `roster.d/production`:

```sh
curl -sSk https://localhost:8000/run \
    -H 'Accept: application/x-yaml' \
    -d client=ssh \
    -d tgt='*' \
    -d fun=test.ping \
    -d roster_file=production \
    -d username=salt_api \
    -d password=4wesome-Pass0rd \
    -d eauth=pam
```

Los hosts deben estar ya en `known_hosts`.

> [!WARNING]
> `roster.d/` no restringe qué rosters puede usar cada usuario de la API, así que habilita el cliente `ssh` solo si
> confías en todos tus usuarios de la API.

#### Destinos con Otras Versiones de Python

`salt-ssh` envía a los destinos los módulos de Python de `salt-master`, y puede que algunos no funcionen con versiones
antiguas de Python. Para estos destinos, establece `SALT_SSH_PYTHON_VERSIONS` con sus versiones de Python (p. ej.
`3.9`, o `3.9.20` para una versión exacta). Al arrancar, el contenedor las instala con [`uv`](https://docs.astral.sh/uv/)
en `/opt/salt-ssh/python<MAJOR.MINOR>`, con los módulos de Python fijados por los archivos lock de su versión de Salt.

Añade esta opción al comando `docker run` anterior:

```sh
    --env 'SALT_SSH_PYTHON_VERSIONS=3.9' \
```

Después, añade una entrada a
[`ssh_ext_alternatives`](https://docs.saltproject.io/en/latest/topics/ssh/ssh_ext_alternatives.html)
en tu archivo `config/ssh.conf`:

```yml
# config/ssh.conf
ssh_ext_alternatives:
  python3.9: # Espacio de nombres: cualquier nombre
    py-version: [3, 9]
    path: /opt/salt-ssh/salt # El paquete salt de salt-master. Es un alias a la instalación 'onedir'.
    auto_detect: True
    py_bin: /opt/salt-ssh/python3.9/bin/python-isolated
```

Ten en cuenta que:

- Solo puedes indicar las versiones de Python soportadas por la versión de Salt de esta imagen (las de
  `/opt/salt-ssh/locks`), salvo la versión de Python de `salt-master`.
- `py_bin` debe ser `bin/python-isolated`, no `bin/python`, para que no cargue los módulos de Python de `salt-master`.
- Ejecuta `salt-ssh` con `--regen-thin` (`-t`) después de cambiar `ssh_ext_alternatives`.
- El contenedor necesita acceso a Internet para instalar las versiones de Python cada vez que se crea (al reiniciarlo,
  las reutiliza).
- Puedes ignorar los errores `Could not auto detect file location for module ...` sobre módulos antiguos, como
  `singledispatch` o `ssl_match_hostname`.

### Salt Exporter

[`salt-exporter`](https://kpetremann.github.io/salt-exporter/) es un _exporter_ de Prometheus que genera métricas a
partir de los eventos de Salt: trabajos nuevos, respuestas de los minions, duración de los trabajos o el resultado de
los _highstates_, entre otras.

Por defecto está desactivado. Para habilitarlo, establece la variable de entorno `SALT_EXPORTER_ENABLED=True` y publica
el puerto `2112`, donde `salt-exporter` sirve las métricas (`http://<host>:2112/metrics`):

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 --publish 2112:2112 \
    --env 'SALT_EXPORTER_ENABLED=True' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

El endpoint de métricas no tiene autenticación. Aunque no publiques el puerto `2112`, cualquier contenedor de la misma
red de Docker (Compose, Swarm) puede acceder a él. Las métricas no contienen secretos, pero sí revelan los IDs de tus
minions y los trabajos que ejecutas. Puedes servirlas por TLS con la sección `tls` de `config.yml`, pero eso solo cifra
el tráfico. Si lo activas, usa rutas absolutas dentro del contenedor para el certificado y la clave (por ejemplo, dentro
de `/home/salt/data/salt-exporter/`) y establece `scheme: https` en la configuración de _scrape_ de Prometheus.

#### Configuración de Salt Exporter

`salt-exporter` funciona con su configuración por defecto, pero puedes personalizarla con un archivo `config.yml`
opcional, dentro de un directorio `salt-exporter/`. Por ejemplo, para ignorar los trabajos ejecutados con `test=True` o
`mock=True`:

```yml
# salt-exporter/config.yml
metrics:
  global:
    filters:
      ignore-test: true
      ignore-mock: true
```

Monta este directorio en `/home/salt/data/salt-exporter/` (puedes cambiar esta ruta con `SALT_EXPORTER_DIR`):

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 --publish 2112:2112 \
    --env 'SALT_EXPORTER_ENABLED=True' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/salt-exporter/:/home/salt/data/salt-exporter/:ro \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

El archivo se lee al arrancar el contenedor. Si lo creas o lo modificas, reinicia el contenedor para aplicar los
cambios.

Todas las opciones disponibles están en la
[documentación de configuración de `salt-exporter`](https://kpetremann.github.io/salt-exporter/salt-exporter/configuration/).

Los mensajes de `salt-exporter` se escriben en `supervisor/salt-exporter.log`, dentro del directorio de logs
(`/home/salt/data/logs/`).

> [!NOTE]
> La imagen gestiona estos parámetros de `salt-exporter`, así que no tienen efecto si los defines en `config.yml`:
>
> - `log-level`: usa la variable de entorno `SALT_EXPORTER_LOG_LEVEL`. Los valores admitidos están en la
>   [documentación de `salt-exporter`](https://kpetremann.github.io/salt-exporter/salt-exporter/configuration/#global-parameters).
> - `ipc-file` y `pki-dir`: apuntan al bus de eventos y al directorio de claves de `salt-master`.
>
> Si cambias `listen-port` en `config.yml`, publica ese puerto en lugar del `2112`.

#### Configuración de los Minions

`salt-exporter` solo ve los eventos que llegan al bus de eventos de `salt-master`, así que algunas métricas dependen de
cómo estén configurados tus minions:

- **_Highstates_ programados.** Los trabajos que lanza el programador del minion envían su resultado a `salt-master`
  por defecto. No les pongas `return_job: False`, o `salt-exporter` nunca verá tus _highstates_ programados.
- **Latido.** `salt_health_last_heartbeat` se actualiza con los eventos del
  [beacon `status`](https://docs.saltproject.io/en/latest/ref/beacons/all/salt.beacons.status.html). Sin él, la métrica
  conserva la hora a la que arrancó `salt-exporter` y no puedes saber si un minion está desconectado. Basta con que el
  beacon envíe `time`, que es lo más ligero.

```yml
# /etc/salt/minion.d/salt-exporter.conf
schedule:
  highstate:
    function: state.highstate
    hours: 1

beacons:
  status:
    - interval: 300
    - time:
        - all
```

Reinicia `salt-minion` para aplicar los cambios.

#### Prometheus

Añade el contenedor como destino en la configuración de Prometheus:

```yml
# prometheus.yml
scrape_configs:
  - job_name: salt-master
    static_configs:
      - targets:
          - salt-master.example.com:2112
```

#### Dashboards de Grafana

En [`docs/grafana/`](/docs/grafana) hay dos dashboards de Grafana. Para usarlos, ve a _Dashboards › New › Import_ en
Grafana, sube el archivo JSON y elige tu fuente de datos de Prometheus en el selector _Data source_ del dashboard.

##### Salt Exporter

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="/docs/grafana/salt-exporter-dark.gif">
  <source media="(prefers-color-scheme: light)" srcset="/docs/grafana/salt-exporter-light.gif">
  <img alt="Dashboard Salt Exporter." src="/docs/grafana/salt-exporter-light.gif">
</picture>

[`salt-exporter.json`](/docs/grafana/salt-exporter.json) muestra el estado de tus minions con las métricas de
`salt-exporter`: el resultado y la duración del último _highstate_ de cada minion, su historial, los minions
desconectados, y los trabajos y respuestas que recibe `salt-master`.

Puedes filtrar por job de Prometheus (etiqueta `job`) y por minion, y elegir tras cuánto tiempo sin latido se
considera desconectado un minion (`Offline after`, 15 minutos por defecto, tres latidos perdidos del beacon anterior).
Los paneles de _highstate_ necesitan que los _highstates_ programados devuelvan su resultado a `salt-master` (lo que
ocurre por defecto), y los paneles `Connection` y `Offline minions`, el beacon `status` (consulta
[Configuración de los Minions](#configuración-de-los-minions)).

##### Salt Highstate by Host

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="/docs/grafana/salt-highstate-by-host-dark.gif">
  <source media="(prefers-color-scheme: light)" srcset="/docs/grafana/salt-highstate-by-host-light.gif">
  <img alt="Dashboard Salt Highstate by Host." src="/docs/grafana/salt-highstate-by-host-light.gif">
</picture>

[`salt-highstate-by-host.json`](/docs/grafana/salt-highstate-by-host.json) muestra el detalle del último _highstate_
de cada minion: el número de estados fallidos, cambiados y correctos, la duración de la ejecución y los estados
fallidos con sus comentarios.

Estas métricas no las genera `salt-exporter`. Cada minion las escribe con el returner `prometheus_textfile` de
[`saltext.prometheus`](https://github.com/salt-extensions/saltext-prometheus) en el directorio que lee el
[textfile collector](https://github.com/prometheus/node_exporter#textfile-collector) de `node_exporter` (o de Grafana
Alloy):

```sh
salt-pip install saltext.prometheus
```

Añade el returner al _highstate_ programado del archivo de
[Configuración de los Minions](#configuración-de-los-minions):

```yml
# /etc/salt/minion.d/salt-exporter.conf
schedule:
  highstate:
    function: state.highstate
    hours: 1
    returner: prometheus_textfile

beacons:
  status:
    - interval: 300
    - time:
        - all

prometheus_textfile.filename: /var/lib/node_exporter/textfile_collector/salt.prom
prometheus_textfile.mode: "0644"
prometheus_textfile.show_failed_states: True
```

> [!NOTE]
> El dashboard une estas métricas con los latidos de `salt-exporter` para mostrar el ID completo del minion, así que
> también necesita el beacon `status`. La etiqueta `instance` de las métricas de `node_exporter` debe ser el nombre
> corto del host del minion (`web-01` para `web-01.example.com`). Por ejemplo:
>
> ```yml
> # prometheus.yml
> scrape_configs:
>   - job_name: node
>     static_configs:
>       - targets:
>           - web-01.example.com:9100
>         labels:
>           instance: web-01
> ```

### Mapeo de Host

Por defecto, el contenedor está configurado para ejecutar `salt-master` como usuario y grupo `salt` con `uid` y `gid` `1000`. Desde el host los volúmenes de datos montados se mostrarán con propiedad del _usuario:grupo_ `1000:1000`. Esto puede tener efectos desfavorables si los ids no coinciden o si los permisos de los archivos montados son muy restrictivos. Especialmente el directorio de claves y sus contenidos.

También, los procesos internos del contenedor se mostrarán como propiedad del usuario/grupo `1000`. Para evitar esto, el contenedor puede configurarse para mapear los `uid` y `gid` para que coincidan con los ids del host estableciendo las variables de entorno `PUID` y `PGID`. El siguiente comando asocia los ids para que coincidan con el usuario y grupo actual del host.

```sh
docker run --name salt_master -it --rm \
    --publish 4505:4505 --publish 4506:4506 \
    --env "PUID=$(id -u)" --env "PGID=$(id -g)" \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

### Servidor de Archivos Git

Esta imagen integra [PyGit2](https://www.pygit2.org) como _backend_ de `gitfs` para permitir a Salt servir archivos desde repositorios git.

Puede habilitarse añadiendo `gitfs` a la lista de [`fileserver_backend`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#std:conf_master-fileserver_backend) (ver [Parámetros de Configuración Disponibles](#parámetros-de-configuración-disponibles)), y configurando uno o más repositorios en [`gitfs_remotes`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#std:conf_master-gitfs_remotes).

> [!NOTE]
> Algunas veces, el proceso `salt-mater` puede reiniciarse automáticamente. Si esto ocurre mientras gitfs está actualizando
> repositorios, puede que archivos de bloqueo queden sin eliminar, lo que impide que gitfs pueda actualizar los repositorios.
>
> La solución más sencilla para resolver esta situación, es limpiar la caché del contenedor reiniciándolo. Pero, si esto ocurre
> con frecuencia, y `salt-master` no está configurado para trabajar en modo _multimaster_ compartiendo cachés (por ejemplo,
> usando CephFS o NFS), entonces puede ser útil configurar estos dos parámetros a `False`:
>
> ```yaml
> gitfs_global_lock: False
> git_pillar_global_lock: False
> ```

#### PyGit2

Puedes crear una clave ssh para `pygit2` con el siguiente comando:

```sh
ssh-keygen -t ed25519 -C  -f gitfs_ssh -C 'gitfs_ed25519@example.com'
```

Y colocarla donde quieras dentro del contenedor. Luego, especifica su ruta con los parámetros de configuración: `gitfs_pubkey` y `gitfs_privkey` en tu archivo de configuración `gitfs.conf`.

Por ejemplo:

```yml
# config/gitfs.conf
gitfs_provider: pygit2
gitfs_privkey: /home/salt/data/keys/gitfs/gitfs_ssh
gitfs_pubkey: /home/salt/data/keys/gitfs/gitfs_ssh.pub
```

> [!WARNING]
> La imagen se ha probado con una clave ssh de tipo _ed25519_.
>
> Alternativamente, puedes crear una nueva clave RSA con _hashing_ SHA2 de la siguiente manera:
>
> ```sh
> ssh-keygen -t rsa-sha2-512 -b 4096 -f gitfs_ssh -C 'gitfs_rsa4096@example.com'
> ```

### Claves GPG para Desencriptar Pillar

Salt puede utilizar claves GPG para desencriptar datos de pillar. Esta imagen está lista para importar tus claves GPG desde el directorio `gpgkeys` dentro del directorio `keys`.

La clave privada debe llamarse `private.key` y la clave pública `pubkey.gpg`.

Si quieres proporcionar estas claves a través de _secrets_, puedes establecer las variables de entorno `SALT_GPG_PRIVATE_KEY_FILE` y `SALT_GPG_PUBLIC_KEY_FILE` para especificar la ruta a los archivos dentro del contenedor.

Por ejemplo:

```yml
# compose.yml
services:
  salt-master:
    ...
    env:
      SALT_GPG_PRIVATE_KEY_FILE: /run/secrets/private.key
      SALT_GPG_PUBLIC_KEY_FILE: /run/secrets/pubkey.gpg
```

En este caso, las clave se enlazarán simbólicamente al directorio `gpgkeys`.

Es importante que la clave privada no tenga contraseña para poder ser importada por Salt.

Para generar una clave GPG y exportar el par privado/público puedes usar los siguientes comandos:

```sh
# Crear clave - Recuerda: Deja la contraseña en vacía!
gpg --gen-key

# Comprobar claves GPG
gpg --list-secret-keys
gpg: checking the trustdb
gpg: marginals needed: 3  completes needed: 1  trust model: pgp
gpg: depth: 0  valid:   1  signed:   0  trust: 0-, 0q, 0n, 0m, 0f, 1u
gpg: next trustdb check due at 2024-11-09
/tmp/gpgkeys/pubring.kbx
--------------------
sec   rsa3072 2022-11-10 [SC] [expires: 2024-11-09]
      CB032BA54F21722945FDDE399CE3DB8AE37D28B7
uid           [ultimate] Carlos Alvaro <github@cdalvaro.io>
ssb   rsa3072 2022-11-10 [E] [expires: 2024-11-09]

KEY_ID=github@cdalvaro.io

# Dejar de anunciar AEAD, para que cualquier cliente cifre en el formato estándar (ver abajo)
gpg --compliance=gnupg --edit-key "${KEY_ID}"
gpg> setpref AES256 AES192 AES SHA512 SHA384 SHA256 SHA224 ZLIB BZIP2 ZIP Uncompressed
gpg> save

# Exportar el par de claves pública/privada
mkdir -p keys/gpgkeys
gpg --armor --export "${KEY_ID}" > keys/gpgkeys/pubkey.gpg
gpg --export-secret-keys --export-options export-backup -o keys/gpgkeys/private.key "${KEY_ID}"
```

GnuPG 2.3 y posteriores marcan las claves nuevas como compatibles con AEAD. Las compilaciones de GnuPG sin los parches
de Debian (Homebrew, Fedora, RHEL…) cifran entonces para esa clave en el formato OCB de LibrePGP, en lugar del
estándar (SEIPD), y `--rfc4880` no lo evita. La imagen descifra los dos formatos, pero cada pillar acabaría en el
formato de la máquina que lo cifró. Quitar AEAD de las preferencias de la clave hace que todos los clientes usen el
formato estándar. Debian y Ubuntu solo quitan la marca AEAD con `--compliance=gnupg`. Después,
`gpg --list-keys --list-options show-pref-verbose "${KEY_ID}"` muestra `Features: MDC, Keyserver no-modify`.

Si la clave ya está en uso, ejecuta el mismo `setpref` y vuelve a exportar `pubkey.gpg`. Cada máquina que cifre para
ella tiene que importar la clave pública nueva una vez.

Más información acerca de esta funcionalidad disponible en la [documentación oficial](https://docs.saltproject.io/en/latest/ref/renderers/all/salt.renderers.gpg.html).

#### Cómo Encriptar Datos

Puedes encriptar cadenas utilizando el siguiente ejemplo:

```sh
echo -n 'Super secret pillar' | gpg --armor --batch --trust-model always --encrypt --recipient "${KEY_ID}"
```

O puedes encriptar archivos utilizando el siguiente ejemplo:

```sh
gpg --armor --batch --trust-model always --encrypt --recipient "${KEY_ID}" \
  --output /tmp/gpg_id_ed25519 ~/.ssh/id_ed25519
cat /tmp/gpg_id_ed25519
```

En macOS, puedes enviar la salida a `pbcopy` para copiar los datos encriptados al portapapeles. Si estás usando Linux, puedes usar `xclip` o `xsel`.

### Fórmulas de Terceros

Puedes añadir fórmulas de terceros a tu configuración simplemente añadiéndolas a tus `gitfs_remotes`:

```yml
# fileserver.conf
fileserver_backend:
  - roots
  - gitfs

# gitfs.conf
gitfs_provider: pygit2
gitfs_remotes:
  - https://github.com/saltstack-formulas/apache-formula
  - https://github.com/aokiji/salt-formula-helm.git
```

Esta es la manera [recomendada por Salt](https://docs.saltproject.io/en/latest/topics/development/conventions/formulas.html#adding-a-formula-as-a-gitfs-remote) de hacerlo, y puedes ir a la sección [Servidor de Archivos Git](#servidor-de-archivos-git) de este documento si necesitas ayuda para configurar el servicio.

Puedes encontrar grupos de fórulas en los siguientes repositorios de GitHub:

- [Official Salt Formulas](https://github.com/saltstack-formulas)
- [Unofficial Salt Formulas](https://github.com/salt-formulas)

Aunque, como se menciona en la [documentación del Proyecto Salt](https://docs.saltproject.io/en/latest/topics/development/conventions/formulas.html#adding-a-formula-as-a-gitfs-remote), se recomienda hacer un _fork_ de las fórmulas deseadas para evitar cambios inesperados en tu infraestructura.

Sin embargo, a veces puedes necesitar cargar algunas fórmulas que no están disponibles en un repositorio git, y quieres tenerlas separadas de tu directorio `srv` principal.

Para este caso, puedes montar un volumen que contenga todas tus fórmulas de terceros separadas en subdirectorios en `/home/salt/data/3pfs/`, y se añadirán automáticamente a la configuración del master cuando tu contenedor arranque.

```sh
# 3pfs directory content
3pfs
├── custom-formula
├── golang-formula
└── vim-formula
```

```sh
docker run --name salt_master -it --rm \
    --publish 4505:4505 --publish 4506:4506 \
    --env "PUID=$(id -u)" --env "PGID=$(id -g)" \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/3pfs/:/home/salt/data/3pfs/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Si necesitas añadir más fórmulas de terceros, puedes añadirlas y reiniciar el contenedor, o introducir el siguiente comando tras añadirlas:

```sh
docker exec -it salt_master /sbin/entrypoint.sh app:reload-3rd-formulas
```

El archivo de configuración `file_roots` se actualizará con las fórmulas existentes y el servicio `salt-master` se reiniciará para recargar la nueva configuración.

### Paquetes Extra de Python

Algunas fórmulas pueden depender de paquetes de Python que no están incluidos en la instalación por defecto de Salt. Puedes añadir estos paquetes estableciendo la variable de entorno `PYTHON_PACKAGES_FILE` con una ruta absoluta que apunte a un archivo `requirements.txt` dentro del contenedor.

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env SALT_LOG_LEVEL="info" \
    --env PYTHON_PACKAGES_FILE=/home/salt/data/other/requirements.txt \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/requirements.txt:/home/salt/data/other/requirements.txt \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Esto instalará los paquetes listados en el archivo `requirements.txt` en el contenedor antes de que `salt-master` arranque.

Alternativamente, puedes establecer la variable de entorno `PYTHON_PACKAGES` con una lista de paquetes de Python a instalar.

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env SALT_LOG_LEVEL="info" \
    --env PYTHON_PACKAGES="docker==7.0.0 redis" \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Aunque ambos métodos están soportados, son mutuamente excluyentes. Si las dos variables de entorno están definidas, `PYTHON_PACKAGES_FILE` tendrá prioridad.

### Logs

La salida de `salt-master` se redirige directamente al `stdout` y `stderr` del contenedor. Sin embargo, también se escriben dentro de `/home/salt/data/logs/`.

Dentro del directorio puedes encontrar los logs de `supervisor/` y `salt/`.

Puedes acceder a todos los logs montando el volumen: `/home/salt/data/logs/`. Los logs de Salt tienen
permisos `0640`, así que léelos desde el host con el usuario indicado en `PUID`.

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Consulta la sección [Parámetros de Configuración Disponibles](#parámetros-de-configuración-disponibles) para configurar logrotate.

### Comprobación de Salud (Healthcheck)

Esta imagen incluye un script de [healthcheck](https://docs.docker.com/engine/reference/builder/#healthcheck): `/usr/local/sbin/healthcheck` (aunque está deshabilitado por defecto). Es útil para comprobar si el servicio `salt-master` está vivo y responde.

Si ejecutas esta imagen bajo k8s, puedes definir un _comando de liveness_ como se explica [aquí](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/#define-a-liveness-command).

Si estás ejecutando tu instancia de salt detrás de un proxy reverso, puedes deshabilitar SSL estableciendo la variable de entorno `SALT_API_DISABLE_SSL` a `True`.

Si usas `docker compose` como orquestador de contenedores, puedes añadir las siguientes entradas a tu `compose.yml`:

```yml
services:
  master:
    container_name: salt_master
    image: ghcr.io/cdalvaro/docker-salt-master:latest
    healthcheck:
      test: ["CMD", "/usr/local/sbin/healthcheck"]
      interval: 5m
      timeout: 30s
      retries: 3
      start_period: 1m
      start_interval: 30s
```

(Más información sobre healthcheck usando `docker compose` en la [documentación oficial](https://docs.docker.com/compose/compose-file/#healthcheck)).

O, si lanzas tu contenedor [con docker](https://docs.docker.com/engine/reference/run/#healthcheck):

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --health-cmd='/usr/local/sbin/healthcheck' \
    --health-start-period=30s \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Finalmente, puedes comprobar manualmente la salud del contenedor ejecutando el siguiente comando:

```sh
docker inspect --format "{{json .State.Health }}" salt_master | jq
```

La salida será algo parecida a esto:

```json
{
  "Status": "healthy",
  "FailingStreak": 0,
  "Log": [
    {
      "Start": "2020-05-23T16:47:55.1046568Z",
      "End": "2020-05-23T16:48:02.3381442Z",
      "ExitCode": 0,
      "Output": ""
    }
  ]
}
```

El script envía una petición a `salt-master` y espera su respuesta. A los minions no les envía nada. Si el tiempo de
espera por defecto (`20s`) no es suficiente para tu configuración,
puedes establecer la variable de entorno `SALT_HEALTHCHECK_TIMEOUT_JOBS_ACTIVE` al valor que mejor se ajuste a tu caso.

#### Autocura (Autoheal)

Si ejecutas tu instancia de `docker-salt-master` con el _healthcheck_ habilitado, puedes usar la imagen [willfarrell/autoheal](https://github.com/willfarrell/docker-autoheal) para reiniciar automáticamente tu contenedor si el _healthcheck_ falla.

```sh
docker run -d \
  --name autoheal \
  --restart=always \
  -e AUTOHEAL_CONTAINER_LABEL=all \
  -v /var/run/docker.sock:/var/run/docker.sock \
  willfarrell/autoheal
```

Este contenedor vigilará tus contenedores y reiniciará las instancias que fallen.

### SaltGUI

Hay un conjunto de imáges dedicadas con tags `-gui` que incluyen soporte integrado para [SaltGUI](https://github.com/erwindon/SaltGUI) `1.35.1`.

Estas imágenes tienen habilitado por defecto `salt-api`. Sin embargo, qué [permisos](https://docs.saltproject.io/en/latest/topics/eauth/access_control.html) asignes al usuario `salt-api` depende de tus necesidades específicas. Hay información más detallada sobre los permisos en la [documentación de SaltGUI](https://github.com/erwindon/SaltGUI/blob/master/docs/PERMISSIONS.md).

A continuación tienes un ejemplo de como correr el contenedor con SaltGUI habilitado.

#### Crea un Fichero de Configuración de Salt API

Primero, crea un archivo de configuración para `salt-api` con los permisos que quieras asignar al usuario. Puedes usar esta configuración como punto de partida:

```yml
# config/salt_api.conf
netapi_enable_clients:
  - local
  - local_async
  - local_batch
  - local_subset
  - runner
  - runner_async

external_auth:
  pam:
    saltgui:
      - .*
      - "@runner"
      - "@wheel"
      - "@jobs"
      - "@events"
```

> [!NOTE]
> Desde Salt `3008.6` y `3007.18`, SaltGUI necesita `@events` en su ACL de `external_auth` para recibir los eventos en vivo del stream `/events` de salt-api ([CVE-2026-41865](https://saltproject.io/blog/advisory-3006-31-3007-18-3008-6/#cve-2026-41865)).

#### Inicia el Contenedor

Cuando tengas listo el fichero de configuración, inicia el contenedor con el siguiente comando:

```bash
docker run --name salt_master_gui --detach \
    --publish 4505:4505 --publish 4506:4506 --publish 8000:8000 \
    --env 'SALT_API_USER=saltgui' \
    --env 'SALT_API_USER_PASS=4wesome-Pass0rd' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest-gui
```

> [!NOTE]
> El usuario usado en la sección `external_auth.pam` (`saltgui`) debe coincidir con el valor asignado a la variable de entorno `SALT_API_USER`.

Si planeas usar un servicio de autenticación externa, como LDAP, consulta la sección [Autenticación Externa](#autenticación-externa).

#### Access SaltGUI

Una vez el contenedor esté levantado, puedes acceder a la interfaz de SaltGUI desde: https://localhost:8000

### Parámetros de Configuración Disponibles

Por favor, consulta la ayuda del comando `docker run` para ver la información del la opción `--env-file` con la que puedes especificar todas las variables de entorno requeridas en un solo archivo. Esto te ahorrará escribir un comando `docker run` potencialmente largo. Alternativamente, puedes usar `docker compose`.

A continuación puedes encontrar una lista con las opciones disponibles que pueden ser usadas para personalizar tu instalación de `docker-salt-master`.

| Parámetro                                                                                                                             | Descripción                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| :------------------------------------------------------------------------------------------------------------------------------------ | :---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `DEBUG`                                                                                                                               | Establece esta opción a `True` para que la salida sea más _verbosa_.                                                                                                                                                                                                                                                                                                                                                                                                          |
| `TIMEZONE` / `TZ`                                                                                                                     | Establece la zona horaria del contenedor. Por defecto: `UTC`. Se espera que el valor proporcionado esté en forma canónica. Por ejemplo: `Europe/Madrid`. Lista completa de [valores válidos](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones).                                                                                                                                                                                                                   |
| `PUID`                                                                                                                                | Establece el uid del usuario `salt` al valor indicado. Por defecto: `1000`.                                                                                                                                                                                                                                                                                                                                                                                                   |
| `PGID`                                                                                                                                | Establece el gid del usuario `salt` al valor indicado. Por defecto: `1000`.                                                                                                                                                                                                                                                                                                                                                                                                   |
| `PYTHON_PACKAGES`                                                                                                                     | Lista de paquetes extra de Python a instalar. Por defecto: _Sin establecer_.                                                                                                                                                                                                                                                                                                                                                                                                  |
| `PYTHON_PACKAGES_FILE`                                                                                                                | Ruta absoluta interna del contenedor apuntando a un fichero requirements.txt con paquetes de Python extra a instalar. Tiene preferencia sobre `PYTHON_PACKAGES`. Por defecto: _Sin establecer_                                                                                                                                                                                                                                                                                |
| `SALT_RESTART_MASTER_ON_CONFIG_CHANGE`                                                                                                | Establece el valor a `True` para reiniciar el servicio `salt-master` cuando se detecte un cambio en los archivos de configuración. Por defecto: `False`.                                                                                                                                                                                                                                                                                                                      |
| [`SALT_LOG_LEVEL`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#log-level)                                     | El nivel de los mensajes que se enviarán a la consola. Valores aceptados: 'garbage', 'trace', 'debug', info', 'warning', 'error', 'critical'. Por defecto: `warning`.                                                                                                                                                                                                                                                                                                         |
| `SALT_LOG_ROTATE_FREQUENCY`                                                                                                           | Frecuencia de rotado de logs. Valores aceptados: 'daily', 'weekly', 'monthly', y 'yearly'. Por defecto: `weekly`.                                                                                                                                                                                                                                                                                                                                                             |
| `SALT_LOG_ROTATE_RETENTION`                                                                                                           | Conserva los últimos `x` archivos de log y borra los anteriores. Por defecto: `52`.                                                                                                                                                                                                                                                                                                                                                                                           |
| [`SALT_LEVEL_LOGFILE`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#log-level-logfile)                         | El nivel de los mensajes que se enviarán al archivo de log. Valores aceptados: 'garbage', 'trace', 'debug', info', 'warning', 'error', 'critical'. Por defecto: `SALT_LOG_LEVEL`.                                                                                                                                                                                                                                                                                             |
| `SALT_MASTER_KEY_FILE`                                                                                                                | La ruta del par de archivos de la clave del master {pem,pub} sin sufijos. Las claves se copiarán al directorio `pki`. Es útil cuando se quieren cargar las claves usando _secrets_. Por defecto: _No establecida_.                                                                                                                                                                                                                                                            |
| [`SALT_API_ENABLED`](https://docs.saltproject.io/en/latest/ref/cli/salt-api.html)                                                     | Habilita el servicio `salt-api`. Por defecto: `False`.                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `SALT_API_USER`                                                                                                                       | Establece el nombre de usuario para el servicio `salt-api`. Por defecto: `salt_api`.                                                                                                                                                                                                                                                                                                                                                                                          |
| `SALT_API_USER_PASS_FILE`                                                                                                             | Archivo con la contraseña para el usuario `SALT_API_USER`. Usa esta variable para establecer la ruta del archivo que contiene la contraseña del usuario `SALT_API_USER`. Es útil para cargar la contraseña usando _secrets_. Esta variable tiene preferencia frente a `SALT_API_USER_PASS`. Por defecto: _No establecida_.                                                                                                                                                    |
| `SALT_API_USER_PASS`                                                                                                                  | Contraseña del usuario `SALT_API_USER`. Requerida si `SALT_API_ENABLED` es `True`, `SALT_API_USER` no está vacía y no se ha definido `SALT_API_USER_PASS_FILE`. Por defecto: _No establecida_.                                                                                                                                                                                                                                                                                |
| `SALT_API_CERT_CN`                                                                                                                    | _Common name_ en el certificado de `salt-api`. Por defecto: `localhost`.                                                                                                                                                                                                                                                                                                                                                                                                      |
| `SALT_API_DISABLE_SSL`                                                                                                                | Deshabilita SSL para el servidor Cherrypy. **Atención!** Cuando es `True`, tus credenciales de autentificacieon de salt se enviarán sin encriptar. Por defecto: `False`.                                                                                                                                                                                                                                                                                                      |
| [`SALT_EXPORTER_ENABLED`](https://kpetremann.github.io/salt-exporter/)                                                                | Habilita el servicio `salt-exporter`. Por defecto: `False`.                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `SALT_EXPORTER_DIR`                                                                                                                   | Indica el directorio donde buscar el archivo `config.yml` para la configuración de `salt-exporter`. Por defecto: `/home/salt/data/salt-exporter`.                                                                                                                                                                                                                                                                                                                             |
| [`SALT_EXPORTER_LOG_LEVEL`](https://kpetremann.github.io/salt-exporter/salt-exporter/configuration/#global-parameters)                | El nivel de los mensajes de `salt-exporter`. Valores aceptados: 'debug', 'info', 'warn', 'error', 'fatal', 'panic', 'disabled'. Por defecto: `warn`.                                                                                                                                                                                                                                                                                                                          |
| `SALT_MINION_ENABLED`                                                                                                                 | Habilita el servicio `salt-minion`. Por defecto: `False`.                                                                                                                                                                                                                                                                                                                                                                                                                     |
| `SALT_MINION_ID`                                                                                                                      | El id del minion. Por defecto: `builtin.minion`.                                                                                                                                                                                                                                                                                                                                                                                                                              |
| [`SALT_MASTER_SIGN_PUBKEY`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#master-sign-pubkey)                   | Firma las respuestas de `salt-master` con una firma criptográfica usando la clave pública del master. Valores permitidos: `True` o `False`. Por defecto: `False`.                                                                                                                                                                                                                                                                                                             |
| [`SALT_MASTER_USE_PUBKEY_SIGNATURE`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#master-use-pubkey-signature) | En lugar de calcular la firma para cada respuesta, usa una firma pre-calculada. Esta opción requiere que `SALT_MASTER_SIGN_PUBKEY` sea `True`. Valores posibles: `True` or `False`. Por defecto: `False`.                                                                                                                                                                                                                                                                     |
| [`SALT_MASTER_SIGN_KEY_NAME`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#master-sign-key-name)               | El nombre del par de claves de firma sin sufijo. Por defecto: `master_sign`.                                                                                                                                                                                                                                                                                                                                                                                                  |
| `SALT_MASTER_SIGN_KEY_FILE`                                                                                                           | La ruta al par de archivos de clave de firma {pem,pub} sin sufijos. El par de archivos se copiará al directorio `pki` si no existían previamente. Útil para cargar las claves usando _secrets_. Por defecto: _No establecida_.                                                                                                                                                                                                                                                |
| [`SALT_MASTER_PUBKEY_SIGNATURE`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#master-pubkey-signature)         | El nombre del fichero en el directorio `pki` del master que contiene la firma pre-calculada de la clave pública. Por defecto: `master_pubkey_signature`.                                                                                                                                                                                                                                                                                                                      |
| `SALT_MASTER_PUBKEY_SIGNATURE_FILE`                                                                                                   | La ruta del archivo con la firma pre-calculada de la clave pública de salt-master. La clave se copiará al directorio `pki` si no existe previamente un archivo con el nombre `SALT_MASTER_PUBKEY_SIGNATURE`. Útil para cargar el archivo usando _secrets_. Por defecto: _No establecida_.                                                                                                                                                                                     |
| `SALT_GPG_PRIVATE_KEY_FILE`                                                                                                           | La ruta de la clave GPG privada para desencriptar contenidos. Útil para cargar la clave usando _secrets_. Por defecto: _No establecida_.                                                                                                                                                                                                                                                                                                                                      |
| `SALT_GPG_PUBLIC_KEY_FILE`                                                                                                            | La ruta de la clave GPG pública para desencriptar contenidos. Útil para cargar la clave usando _secrets_. Por defecto: _No establecida_.                                                                                                                                                                                                                                                                                                                                      |
| [`SALT_REACTOR_WORKER_THREADS`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#reactor-worker-threads)           | El número de procesos de runner/wheel en el reactor. Por defecto: `10`.                                                                                                                                                                                                                                                                                                                                                                                                       |
| [`SALT_WORKER_THREADS`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#worker-threads)                           | El número de hilos para recibir comandos y respuestas de los minions conectados. Por defecto: `5`.                                                                                                                                                                                                                                                                                                                                                                            |
| [`SALT_BASE_DIR`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#file-roots)                                     | La ruta `base` en `file_roots` para buscar los directorios `salt` y `pillar`. Por defecto: `/home/salt/data/srv`.                                                                                                                                                                                                                                                                                                                                                             |
| [`SALT_CONFS_DIR`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#std-conf_master-default_include)               | `salt-master` cargará automáticamente los ficheros de configuración que encuentre en este directorio. Por defecto: `/home/salt/data/config`. Cuando se establece la variable a un valor diferente el valor por defecto, se intentará crear un enlace simbólico apuntando de la variable de entorno a `/home/salt/data/config`. Esto se hace para facilitar que los archivos de configuración puedan usarse en diferentes contenedores refiriéndose todos al mismo directorio. |
| [`SALT_SSH_DIR`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#std-conf_master-roster_file)                     | Directorio con el archivo roster de `salt-ssh` (`roster`) y los archivos roster adicionales que usa `salt-api` (`roster.d/`). Por defecto: `/home/salt/data/salt-ssh`.                                                                                                                                                                                                                                                                                                        |
| `SALT_SSH_PYTHON_VERSIONS`                                                                                                            | Lista de versiones de Python (`MAJOR.MINOR` o `MAJOR.MINOR.PATCH`), separadas por espacios, que se instalan con `uv` para `ssh_ext_alternatives` de `salt-ssh`. Ver [Destinos con Otras Versiones de Python](#destinos-con-otras-versiones-de-python). Por defecto: _No establecida_.                                                                                                                                                                                         |

Cualquier parámetro no listado en la tabla anterior y disponible en el siguiente [enlace](https://docs.saltproject.io/en/latest/ref/configuration/examples.html#configuration-examples-master), puede establecerse creando el directorio `config` y añadiendo en él un archivo `.conf` con los parámetros deseados:

```sh
mkdir config
cat > config/ports.conf << EOF
# The tcp port used by the publisher:
publish_port: 3505
# The port used by the communication interface.
ret_port: 3506
EOF

docker run --name salt_master -d \
    --publish 3505:3505 --publish 3506:3506 \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

## 🧑‍🚀 Uso

Para comprobar que minions están escuchando, se puede ejecutar el siguiente comando directamente desde la máquina donde corre el contenedor de `salt-master`:

```sh
docker exec -it salt_master salt '*' test.ping
```

Para aplicar un estado en todos los minions:

```sh
docker exec -it salt_master salt '*' state.apply [state]
```

## 🧰 Acceso con Shell

Para propósitos de depuración y mantenimiento, es posible que desees acceder a la shell del contenedor. Si estás usando docker versión 1.3.0 o superior, puedes acceder a la shell de un contenedor en ejecución usando el comando `docker exec`.

```sh
docker exec -it salt_master bash
```

## 💀 Reiniciar Servicios

Puedes reiniciar los servicios de los contenedores ejecutando el siguiente comando:

```sh
docker exec -it salt_master entrypoint.sh app:restart [salt-service]
```

Donde `salt-service` es uno de: `salt-master` o `salt-api` (si `SALT_API_ENABLED` está establecido a `True`).

## 🔨 Contribuciones

Quien quiera contribuir a este proyecto, es bienvenido. Y yo realmente aprecio cualquier ayuda.

Antes de empezar a hacer cambios, lee atentamente las siguientes notas para evitar problemas.

> [!WARNING]
> Algunos tests requieren que se ejecute un `salt-minion` no aislado. Así que no ejecutes los tests localmente.
> Los tests se ejecutan automáticamente en GitHub cuando haces _push_ a tus PR.

## 👏 Agradecimientos

Muchas gracias:

- Al equipo [SaltProject](https://saltproject.io) por su excelente proyecto [salt](https://github.com/saltstack/salt).
- A [Erwin Dondorp](https://github.com/erwindon) por [SaltGUI](https://github.com/erwindon/SaltGUI), la interfaz web
  incluida en las imágenes `-gui`.
- A [Kevin Petremann](https://github.com/kpetremann) por [salt-exporter](https://github.com/kpetremann/salt-exporter),
  el _exporter_ de Prometheus para eventos de Salt.
- A [JetBrains](https://www.jetbrains.com) por su licencia _open source_ gratuita [OpenSource](https://jb.gg/OpenSourceSupport).
- A [los Contribuidores](https://github.com/cdalvaro/docker-salt-master/graphs/contributors) por vuestras aportaciones de código y vuestras sugerencias.
- A [los Stargazers](https://github.com/cdalvaro/docker-salt-master/stargazers) por mostrar vuestro apoyo.

<a href="https://www.star-history.com/?repos=cdalvaro%2Fdocker-salt-master&type=date&legend=top-left">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=cdalvaro/docker-salt-master&type=date&theme=dark&legend=top-left&sealed_token=ncXR9Hj8Xj66N25hEeDcXBcgUiTB7lPaJIAaWCZrfXZOGn2uTvYfOdSLLUqOWUalorCe25R2aNgZqCJwCN9u0_UxPd_vxyqMz9yHSpTQ9rgrPmVDZcf_YlTktlUxgg06IrfOU0TCX7J0GcW6EvNUtRB_9Zsfnz6zNyIpKtizpqCyJIdW6kvB0u3UUabE" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=cdalvaro/docker-salt-master&type=date&legend=top-left&sealed_token=ncXR9Hj8Xj66N25hEeDcXBcgUiTB7lPaJIAaWCZrfXZOGn2uTvYfOdSLLUqOWUalorCe25R2aNgZqCJwCN9u0_UxPd_vxyqMz9yHSpTQ9rgrPmVDZcf_YlTktlUxgg06IrfOU0TCX7J0GcW6EvNUtRB_9Zsfnz6zNyIpKtizpqCyJIdW6kvB0u3UUabE" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=cdalvaro/docker-salt-master&type=date&legend=top-left&sealed_token=ncXR9Hj8Xj66N25hEeDcXBcgUiTB7lPaJIAaWCZrfXZOGn2uTvYfOdSLLUqOWUalorCe25R2aNgZqCJwCN9u0_UxPd_vxyqMz9yHSpTQ9rgrPmVDZcf_YlTktlUxgg06IrfOU0TCX7J0GcW6EvNUtRB_9Zsfnz6zNyIpKtizpqCyJIdW6kvB0u3UUabE" />
 </picture>
</a>

## 📖 Referencias

[![StackOverflow Community][stackoverflow_badge]][stackoverflow_community]
[![Slack Community][slack_badge]][slack_community]
[![Reddit channel][reddit_badge]][subreddit]

- [SaltStack Get Started](https://docs.saltproject.io/en/getstarted/)
- [Salt Table of Contents](https://docs.saltproject.io/en/latest/contents.html)

[reddit_badge]: https://img.shields.io/badge/reddit-saltstack-orange?logo=reddit&logoColor=FF4500&color=FF4500
[subreddit]: https://www.reddit.com/r/saltstack/
[stackoverflow_badge]: https://img.shields.io/badge/stackoverflow-community-orange?logo=stackoverflow&color=FE7A16
[stackoverflow_community]: https://stackoverflow.com/tags/salt-stack
[slack_badge]: https://img.shields.io/badge/slack-@saltstackcommunity-blue.svg?logo=slack&logoColor=4A154B&color=4A154B
[slack_community]: https://saltstackcommunity.herokuapp.com

## 📃 Licencia

Este proyecto está disponible como código abierto bajo los términos de la [Licencia MIT](https://opensource.org/licenses/MIT).
