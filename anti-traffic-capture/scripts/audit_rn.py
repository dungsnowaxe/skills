#!/usr/bin/env python3
"""Audit an Expo/React Native project, or its built APK/AAB/IPA, for capture exposure.

usage: python3 -I audit_rn.py PROJECT_DIR | app.apk | app.aab | app.ipa

Prints locations and key names, never the values of environment variables or suspected secrets.
Each line is a lead to confirm, not a verdict.
"""
import json
import os
import plistlib
import re
import subprocess
import sys
import zipfile
from collections import Counter
from pathlib import Path

SECRET_NAME = re.compile(r"SECRET|PRIVATE|PASSWORD|PASSWD|SERVICE_ROLE|SIGNING|CREDENTIAL|MNEMONIC", re.I)
SECRET_VALUE = {
    "private key block": rb"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----\\?[\srn]+[A-Za-z0-9+/]{40}",
    "AWS access key id": rb"\bAKIA[0-9A-Z]{16}\b",
    "Stripe secret key": rb"\b[sr]k_live_[0-9A-Za-z]{16,}",
    "GitHub token": rb"\bgh[pousr]_[0-9A-Za-z]{36}",
    "Slack token": rb"\bxox[abprs]-[0-9A-Za-z-]{10,}",
    "LLM provider key": rb"\bsk-(?:ant-|proj-)[0-9A-Za-z_-]{20,}",
}

# What the platform config (network security config / Info.plist pins) does for each package.
STACKS = {
    "react-native-webview": "WebView: Android config applies; iOS Info.plist pins do NOT",
    "react-native-nitro-fetch": "Cronet on Android with its own pin file (nitro-fetch-pinning.json): verify on device",
    "nitro-networking": "NitroUI: its Android WebSocket ignores the platform config and cannot be pinned",
    "react-native-ssl-public-key-pinning": "pins RN XHR/Axios only: it misses expo/fetch (global fetch from SDK 56)",
    "react-native-ssl-pinning": "pins only calls made through its own fetch",
    "react-native-blob-util": "own client; check its trusty option is unused",
    "rn-fetch-blob": "own client, unmaintained; check its trusty option is unused",
    "expo-updates": "own client to the update host; use code signing for updates",
    "expo-web-browser": "system browser: outside the app's trust config",
}

RISKS = [
    ("accepts any certificate", r"trusty\s*:\s*true|onReceivedSslError|TrustAllCerts|ALLOW_ALL_HOSTNAME|kTSKEnforcePinning\s*:\s*false|allowsAnyHTTPSCertificate"),
    ("cleartext or ATS opened", r"NSAllowsArbitraryLoads\w*[\"']?\s*:\s*true|usesCleartextTraffic[\"']?\s*[:=]\s*[\"']?true|cleartextTrafficPermitted=\"true\""),
    ("user CAs trusted", r"certificates\s+src=\"user\""),
    ("http:// or ws:// endpoint", r"[\"'`](?:http|ws)://(?!localhost|127\.|10\.|192\.168\.|www\.w3\.org|www\.apple\.com/DTDs|schemas\.)"),
    ("logs auth or bodies", r"console\.\w+\([^)\n]*(?:token|authorization|password|headers|response\.data|config\.data)"),
    ("token in unencrypted storage", r"AsyncStorage\.setItem\([^)\n]*(?:token|session|secret)"),
    ("existing pinning", r"NSPinnedDomains|<pin-set|CertificatePinner|initializeSslPinning|TrustKit|with-capture-hardening"),
    ("OkHttp/URLSession override", r"setOkHttpClientFactory|setCustomClientBuilder|RCTSetCustomNSURLSessionConfigurationProvider|RCTSetCustomSRWebSocketProvider"),
    ("network debugger", r"react-native-network-logger|reactotron|startNetworkLogging"),
]
SOURCE = {".ts", ".tsx", ".js", ".jsx", ".mjs", ".cjs", ".json", ".kt", ".java", ".swift", ".m", ".mm", ".xml", ".plist", ".gradle"}
LIMIT = 12


def section(title, lines):
    print(f"\n## {title}")
    for line in lines or ["none found"]:
        print(f"- {line}")


def project_files(root):
    """Tracked and untracked files, minus ignored ones (so generated ios/android are skipped in CNG)."""
    cmd = ["git", "-C", str(root), "ls-files", "-z", "--cached", "--others", "--exclude-standard"]
    result = subprocess.run(cmd, capture_output=True)
    if result.returncode == 0:
        return [root / os.fsdecode(p) for p in result.stdout.split(b"\0") if p]
    skip = {"node_modules", "Pods", "build", ".git", ".expo"}
    found = []
    for base, dirs, names in os.walk(root):
        dirs[:] = [d for d in dirs if d not in skip]
        found += [Path(base) / n for n in names]
    return found


def audit_project(root):
    package = json.loads((root / "package.json").read_text())
    deps = {**package.get("dependencies", {}), **package.get("devDependencies", {})}
    files = project_files(root)
    relative = [f.relative_to(root).as_posix() for f in files]
    native = [d for d in ("ios", "android") if any(r.startswith(d + "/") for r in relative)]

    expo = re.search(r"\d+", deps.get("expo", ""))
    if "nitro-ui-renderer" in deps:
        fetch = "NitroUI native fetch (Cronet on Android, URLSession on iOS)"
    elif not expo:
        fetch = "React Native fetch (no expo package)"
    elif int(expo.group()) >= 56:
        fetch = "expo/fetch, unless EXPO_PUBLIC_USE_RN_FETCH is set"
    else:
        fetch = "React Native fetch; expo/fetch only where imported"
    section("Project", [
        f"expo {deps.get('expo', 'absent')}, react-native {deps.get('react-native', 'absent')}",
        f"global fetch: {fetch}",
        f"native folders in git: {', '.join(native) or 'none, so change them through config plugins'}",
    ])
    section("Packages with their own network behaviour",
            [f"{name}: {note}" for name, note in STACKS.items() if name in deps])

    hits = {label: [] for label, _ in RISKS}
    patterns = [(label, re.compile(p, re.I)) for label, p in RISKS]
    clients, public, hosts = Counter(), {}, Counter()
    client_re = re.compile(r"new WebSocket\(|new XMLHttpRequest|<WebView\b|new EventSource\(|axios\.create\(|from ['\"]expo/fetch['\"]|URLSession\(|OkHttpClient\b")
    for path, rel in zip(files, relative):
        if path.suffix not in SOURCE or not path.is_file() or path.stat().st_size > 2_000_000:
            continue
        if path.name in {"package-lock.json", "package.json"} or re.search(r"(^|/)(__tests__|__mocks__|fixtures|vendor)/|\.(test|spec|min)\.|with-capture-hardening", rel):
            continue
        for number, line in enumerate(path.read_text(errors="replace").splitlines(), 1):
            for label, pattern in patterns:
                if pattern.search(line) and len(line) < 2000:
                    hits[label].append(f"{rel}:{number}")
            for match in client_re.findall(line):
                clients[(match.strip(), rel)] += 1
            for name in re.findall(r"\b(?:EXPO|NITRO)_PUBLIC_\w+", line):
                public.setdefault(name, f"{rel}:{number}")
            hosts.update(re.findall(r"[\"'`](?:https|wss)://([a-z0-9.-]+\.[a-z]{2,})", line))

    extensions = sorted({r.split("/")[1] for r in relative if re.fullmatch(r"targets/[^/]+/.+\.swift", r)})
    if extensions:
        section("iOS extensions (own Info.plist, so the app's pins do not reach them)", extensions)
    section("Clients created in the app", [f"{what} {rel}" for (what, rel), _ in clients.most_common(25)])
    section("Literal hosts (most used)", [f"{h} x{n}" for h, n in hosts.most_common(15)])
    section("Leads", [
        f"{label}: {', '.join(found[:LIMIT])}{f' (+{len(found) - LIMIT} more)' if len(found) > LIMIT else ''}"
        for label, found in hits.items() if found
    ])
    section("Public env names that look secret (values ship in the bundle)",
            [f"{name} ({where})" for name, where in sorted(public.items()) if SECRET_NAME.search(name)])
    section("Env files in git", [r for r in relative if re.search(r"(^|/)\.env(\.|$)", r) and not r.endswith((".example", ".sample"))])


def android_config(path):
    sdk = os.environ.get("ANDROID_HOME") or str(Path.home() / "Library/Android/sdk")
    tools = sorted(Path(sdk, "build-tools").glob("*/aapt2"), key=lambda p: [int(n) for n in re.findall(r"\d+", p.parent.name)])
    if not tools:
        return ["aapt2 not found (set ANDROID_HOME): manifest and network config not checked"]

    def tree(name):
        run = subprocess.run([str(tools[-1]), "dump", "xmltree", str(path), "--file", name], capture_output=True, text=True)
        return run.stdout if run.returncode == 0 else ""

    manifest = tree("AndroidManifest.xml")
    if not manifest:
        return ["aapt2 could not read the manifest"]
    out = [f"debuggable: {bool(re.search(r':debuggable\(.*=true', manifest))}"]
    reference = re.search(r":networkSecurityConfig\(.*=@(0x[0-9a-f]+)", manifest)
    if not reference:
        cleartext = re.search(r":usesCleartextTraffic\(.*=(true|false)", manifest)
        return out + [f"no network security config; usesCleartextTraffic: {cleartext.group(1) if cleartext else 'default'}"]
    table = subprocess.run([str(tools[-1]), "dump", "resources", str(path)], capture_output=True, text=True).stdout
    entry = re.search(rf"resource {reference.group(1)} \S+\n(?:.*\n)*?.*\(file\) (\S+)", table)
    config = tree(entry.group(1)) if entry else ""
    if not config:
        return out + ["network security config is referenced but could not be read"]
    return out + [
        f"cleartext permitted anywhere: {bool(re.search(r'cleartextTrafficPermitted=.*true', config))}",
        f"user CAs trusted: {'\"user\"' in config}",
        f"pins: {len(re.findall(r'E: pin ', config))}, expiration: {', '.join(sorted(set(re.findall(r'expiration=\"([^\"]+)', config)))) or 'none'}",
    ]


def ios_config(plist):
    ats = plist.get("NSAppTransportSecurity", {})
    pinned = ats.get("NSPinnedDomains", {})
    return [
        f"ATS opened: {[k for k, v in ats.items() if k.startswith('NSAllows') and v and k != 'NSAllowsLocalNetworking'] or 'no'}",
        f"pinned domains: {', '.join(pinned) or 'none'}",
    ]


def audit_artifact(path):
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if path.suffix == ".ipa":
            info = next(n for n in names if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", n))
            section("Info.plist", ios_config(plistlib.loads(archive.read(info))))
        elif path.suffix == ".apk":
            section("Manifest and network security config", android_config(path))
        else:
            section("Manifest", ["AAB manifests are not decoded: build an APK for this check"])
        section("Readable config files", [
            n for n in names if re.search(r"(^|/)\.env|\.(pem|p12|p8|jks|keystore|key|map)$|service.?account.*\.json$", n, re.I)
        ][:40])
        hosts, secrets = Counter(), []
        for name in names:
            if not re.search(r"\.(bundle|jsbundle|hbc|js|json|plist|xml|dex|so)$|app\.config$|resources\.arsc$", name):
                continue
            data = archive.read(name)
            for label, pattern in SECRET_VALUE.items():
                if re.search(pattern, data):
                    secrets.append(f"{label} in {name} (value withheld)")
            if name.endswith((".bundle", ".jsbundle", ".hbc", "assets/main.js")):
                hosts.update(h.decode() for h in re.findall(rb"(?:https|wss)://([a-z0-9.-]+\.[a-z]{2,})", data))
        section("Secret-shaped values", secrets)
        section(f"Hosts readable in the JS bundle ({len(hosts)})", sorted(hosts)[:60])


def main():
    if len(sys.argv) != 2 or sys.argv[1] in {"-h", "--help"}:
        print(__doc__.strip())
        return 2
    target = Path(sys.argv[1]).resolve()
    if target.is_file() and target.suffix in {".apk", ".aab", ".ipa"}:
        audit_artifact(target)
    elif (target / "package.json").is_file():
        audit_project(target)
    else:
        print("expected a directory with package.json, or an .apk, .aab or .ipa file", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
