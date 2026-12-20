set -euo pipefail
umask 077
name="Voice Send Local Signing"
dir="$HOME/Library/Application Support/Voice Send"
mkdir -p "$dir"
if [[ -s "$dir/signing.sha1" ]];then cat "$dir/signing.sha1";exit;fi
if security find-certificate -c "$name" >/dev/null 2>&1;then echo "Existing certificate needs review" >&2;exit 1;fi
t=$(mktemp -d)
cd "$t"
trap 'for file in key cert local.p12 extensions;do if test -f "$file";then unlink "$file";fi;done; rmdir "$t"' EXIT
cat >extensions <<END
[req]
distinguished_name=dn
x509_extensions=ext
prompt=no
[dn]
CN=$name
[ext]
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
END
openssl req -newkey rsa:3072 -nodes -x509 -days 3650 -sha256 -config extensions -keyout key -out cert 2>/dev/null
pass=$(openssl rand -hex 20)
openssl pkcs12 -export -inkey key -in cert -out local.p12 -passout "pass:$pass"
security import local.p12 -k "$HOME/Library/Keychains/login.keychain-db" -P "$pass" -T /usr/bin/codesign -x >&2
openssl x509 -in cert -noout -fingerprint -sha1|cut -d= -f2|tr -d : >"$dir/signing.sha1"
cat "$dir/signing.sha1"
