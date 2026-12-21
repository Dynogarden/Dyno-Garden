"""The test server's own certificates, so phones can use https:// on the local network.

Browsers only install a web app (and run its service worker) from a secure
address. This makes a small private certificate authority (CA) the first time
it runs, and from it a certificate for this computer's network addresses.
Each device installs the CA once (the /https page shows how); after that,
every certificate it signs is trusted there.

- The CA lasts CA_YEARS. The computer's certificate is remade by itself
  whenever this PC's address changes or it gets close to expiring, signed by
  the same CA, so devices never need to install anything again.
- The CA may only vouch for local names (localhost, *.local and the other
  ALLOWED_NAMES): it can't be used to pretend to be a real website by name.
- Its private key is in tools/certs/ (not in git). Don't share that folder.

Needs the cryptography package: python -m pip install --user cryptography
"""
import datetime
import ipaddress
import pathlib
import socket
import ssl
import threading

try:
    from cryptography import x509
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID
except ImportError:      # the server still runs plain http without it
    x509 = None

CERTS = pathlib.Path(__file__).resolve().parent / "certs"
CA_KEY = CERTS / "ca_key.pem"            # secret: anyone with it can sign certificates
CA_CERT = CERTS / "ca.pem"
CA_DOWNLOAD = CERTS / "funky-dino-test-ca.crt"   # the same CA, in the form phones install
SITE_KEY = CERTS / "site_key.pem"
SITE_CERT = CERTS / "site.pem"

CA_YEARS = 10            # how long the CA (installed on each device) lasts
SITE_DAYS = 397          # how long the computer's certificate lasts (Apple allows up to 825)
RENEW_DAYS = 30          # remake it when it has fewer days than this left
CHECK_S = 60             # how often to check whether this PC's address changed
# Names the CA may sign for (each also covers everything ending in ".<name>").
ALLOWED_NAMES = ("localhost", "local", "lan", "home.arpa", "internal")

INSTALL_HINT = "python -m pip install --user cryptography"


def available() -> bool:
    return x509 is not None


def _now() -> datetime.datetime:
    return datetime.datetime.now(datetime.timezone.utc)


def _write_key(path: pathlib.Path, key) -> None:
    path.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                       serialization.NoEncryption()))


def _load_ca():
    key = serialization.load_pem_private_key(CA_KEY.read_bytes(), None)
    return key, x509.load_pem_x509_certificate(CA_CERT.read_bytes())


def _make_ca() -> None:
    key = ec.generate_private_key(ec.SECP256R1())
    name = x509.Name([
        x509.NameAttribute(NameOID.ORGANIZATION_NAME, "Funky Dino World (local testing)"),
        x509.NameAttribute(NameOID.COMMON_NAME, f"Funky Dino World test server CA ({socket.gethostname()})"),
    ])
    now = _now()
    cert = (x509.CertificateBuilder()
            .subject_name(name).issuer_name(name)
            .public_key(key.public_key())
            .serial_number(x509.random_serial_number())
            .not_valid_before(now - datetime.timedelta(days=1))
            .not_valid_after(now + datetime.timedelta(days=365 * CA_YEARS))
            .add_extension(x509.BasicConstraints(ca=True, path_length=0), critical=True)
            .add_extension(x509.KeyUsage(digital_signature=False, content_commitment=False, key_encipherment=False,
                                         data_encipherment=False, key_agreement=False, key_cert_sign=True,
                                         crl_sign=True, encipher_only=False, decipher_only=False), critical=True)
            .add_extension(x509.NameConstraints(
                permitted_subtrees=[x509.DNSName(n) for n in ALLOWED_NAMES], excluded_subtrees=None), critical=True)
            .add_extension(x509.SubjectKeyIdentifier.from_public_key(key.public_key()), critical=False)
            .sign(key, hashes.SHA256()))
    CERTS.mkdir(parents=True, exist_ok=True)
    _write_key(CA_KEY, key)
    CA_CERT.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    CA_DOWNLOAD.write_bytes(cert.public_bytes(serialization.Encoding.DER))


def wanted_names(addresses) -> tuple:
    """(DNS names, IP addresses) the computer's certificate should cover."""
    host = socket.gethostname().lower()
    dns = ["localhost"] + ([f"{host}.local"] if host and "." not in host else [])
    ips = {"127.0.0.1", "::1"}
    for a in addresses:
        try:
            ips.add(str(ipaddress.ip_address(a)))
        except ValueError:
            pass
    return tuple(sorted(dns)), tuple(sorted(ips))


def _site_names(cert) -> tuple:
    san = cert.extensions.get_extension_for_class(x509.SubjectAlternativeName).value
    return (tuple(sorted(san.get_values_for_type(x509.DNSName))),
            tuple(sorted(str(i) for i in san.get_values_for_type(x509.IPAddress))))


def _site_is_fine(names) -> bool:
    if not SITE_CERT.exists() or not SITE_KEY.exists():
        return False
    try:
        cert = x509.load_pem_x509_certificate(SITE_CERT.read_bytes())
        ca = x509.load_pem_x509_certificate(CA_CERT.read_bytes())
        return (cert.issuer == ca.subject and _site_names(cert) == names
                and cert.not_valid_after_utc - _now() > datetime.timedelta(days=RENEW_DAYS))
    except (ValueError, x509.ExtensionNotFound, OSError):
        return False


def _make_site(names) -> None:
    ca_key, ca = _load_ca()
    key = ec.generate_private_key(ec.SECP256R1())
    dns, ips = names
    now = _now()
    cert = (x509.CertificateBuilder()
            .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "Funky Dino World test server")]))
            .issuer_name(ca.subject)
            .public_key(key.public_key())
            .serial_number(x509.random_serial_number())
            .not_valid_before(now - datetime.timedelta(days=1))
            .not_valid_after(min(now + datetime.timedelta(days=SITE_DAYS), ca.not_valid_after_utc))
            .add_extension(x509.BasicConstraints(ca=False, path_length=None), critical=True)
            .add_extension(x509.KeyUsage(digital_signature=True, content_commitment=False, key_encipherment=False,
                                         data_encipherment=False, key_agreement=False, key_cert_sign=False,
                                         crl_sign=False, encipher_only=False, decipher_only=False), critical=True)
            .add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), critical=False)
            .add_extension(x509.SubjectAlternativeName(
                [x509.DNSName(d) for d in dns] + [x509.IPAddress(ipaddress.ip_address(i)) for i in ips]),
                critical=False)
            .add_extension(x509.SubjectKeyIdentifier.from_public_key(key.public_key()), critical=False)
            .add_extension(x509.AuthorityKeyIdentifier.from_issuer_public_key(ca_key.public_key()), critical=False)
            .sign(ca_key, hashes.SHA256()))
    _write_key(SITE_KEY, key)
    SITE_CERT.write_bytes(cert.public_bytes(serialization.Encoding.PEM))


class Certificates:
    """Keeps an up-to-date TLS setup for the https server (`context`)."""

    def __init__(self, addresses_fn, log):
        self.addresses_fn = addresses_fn
        self.log = log
        self.context = None
        self.names = ((), ())
        self._lock = threading.Lock()

    def refresh(self) -> bool:
        """Make the CA if there's none, and remake the computer's certificate if
        this PC's addresses changed or it's close to expiring. True if it changed."""
        with self._lock:
            names = wanted_names(self.addresses_fn())
            if not CA_KEY.exists() or not CA_CERT.exists():
                _make_ca()
                self.log("Made a new certificate authority for https (tools/certs/). "
                         "Devices need to install it once: see /https.")
            if not CA_DOWNLOAD.exists():
                CA_DOWNLOAD.write_bytes(x509.load_pem_x509_certificate(CA_CERT.read_bytes())
                                        .public_bytes(serialization.Encoding.DER))
            fine = _site_is_fine(names)
            if self.context and fine:
                return False
            if not fine:
                _make_site(names)
                self.log("Made the https certificate for " + ", ".join(names[0] + names[1]) + ".")
            ctx = ssl.create_default_context(ssl.Purpose.CLIENT_AUTH)
            ctx.minimum_version = ssl.TLSVersion.TLSv1_2
            ctx.load_cert_chain(SITE_CERT, SITE_KEY)
            self.context = ctx      # new connections use it; open ones carry on
            self.names = names
            return True

    def keep_fresh(self) -> None:
        while True:
            threading.Event().wait(CHECK_S)
            try:
                self.refresh()
            except Exception as e:   # keep serving with the certificate we have
                self.log(f"Couldn't update the https certificate: {e}")


def ca_download() -> bytes:
    return CA_DOWNLOAD.read_bytes() if CA_DOWNLOAD.exists() else b""


def ca_name() -> str:
    if not available() or not CA_CERT.exists():
        return ""
    cert = x509.load_pem_x509_certificate(CA_CERT.read_bytes())
    return cert.subject.get_attributes_for_oid(NameOID.COMMON_NAME)[0].value
