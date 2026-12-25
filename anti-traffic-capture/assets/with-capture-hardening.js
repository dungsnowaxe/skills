// Expo config plugin: native trust hardening for release builds.
// Copy to <project>/plugins/ and list it in app.config. Options:
//   domains: [{ domain, includeSubdomains?, pins: [spkiSha256Base64, ...] }]  CA key pins, two or more
//   expiration: 'YYYY-MM-DD'  Android stops enforcing pins after this date; iOS has no equivalent
//   iosPins: boolean (default true)  set false only for the variant you capture with a proxy
const fs = require('node:fs');
const path = require('node:path');
const { AndroidConfig, withAndroidManifest, withDangerousMod, withInfoPlist } = require('expo/config-plugins');

const RESOURCE = '@xml/network_security_config';
const PIN = /^[A-Za-z0-9+/]{43}=$/;
const HOST = /^(?=.{4,253}$)([a-z0-9-]+\.)+[a-z][a-z0-9-]*$/;

function validate({ domains, expiration }) {
  const fail = (message) => {
    throw new Error(`with-capture-hardening: ${message}`);
  };
  if (!Array.isArray(domains) || domains.length === 0) fail('"domains" is empty');
  for (const { domain, pins } of domains) {
    if (!HOST.test(domain ?? '')) fail(`"${domain}" is not a bare lowercase host name`);
    if (!Array.isArray(pins) || new Set(pins).size < 2) fail(`${domain} needs two different pins (current and backup)`);
    const bad = pins.find((pin) => !PIN.test(pin));
    if (bad) fail(`${domain}: "${bad}" is not a base64 SHA-256 (compute it with spki-pins.sh)`);
  }
  const date = new Date(`${expiration}T00:00:00Z`);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(expiration ?? '') || Number.isNaN(date.getTime())) fail('"expiration" must be YYYY-MM-DD');
  if (date <= new Date()) fail(`"expiration" ${expiration} has passed, so Android would ignore the pins`);
}

const releaseXml = ({ domains, expiration }) => `<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
  <base-config cleartextTrafficPermitted="false">
    <trust-anchors><certificates src="system" /></trust-anchors>
  </base-config>
${domains
  .map(
    ({ domain, includeSubdomains = false, pins }) => `  <domain-config cleartextTrafficPermitted="false">
    <domain includeSubdomains="${Boolean(includeSubdomains)}">${domain}</domain>
    <pin-set expiration="${expiration}">
${pins.map((pin) => `      <pin digest="SHA-256">${pin}</pin>`).join('\n')}
    </pin-set>
  </domain-config>`
  )
  .join('\n')}
</network-security-config>
`;

// A network security config makes Android ignore usesCleartextTraffic, so without this overlay
// debug builds could not load the bundle from Metro over http. It lives in the debug source
// sets, so no release build can contain it.
const DEBUG_XML = `<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
  <base-config cleartextTrafficPermitted="true">
    <trust-anchors>
      <certificates src="system" />
      <certificates src="user" />
    </trust-anchors>
  </base-config>
</network-security-config>
`;

function withAndroid(config, props) {
  config = withAndroidManifest(config, (mod) => {
    const app = AndroidConfig.Manifest.getMainApplicationOrThrow(mod.modResults);
    const existing = app.$['android:networkSecurityConfig'];
    if (existing && existing !== RESOURCE) {
      throw new Error(`with-capture-hardening: ${existing} is already set by another plugin; merge the two files by hand`);
    }
    app.$['android:networkSecurityConfig'] = RESOURCE;
    return mod;
  });
  return withDangerousMod(config, [
    'android',
    (mod) => {
      const files = { main: releaseXml(props), debug: DEBUG_XML, debugOptimized: DEBUG_XML };
      for (const [sourceSet, xml] of Object.entries(files)) {
        const dir = path.join(mod.modRequest.platformProjectRoot, 'app/src', sourceSet, 'res/xml');
        fs.mkdirSync(dir, { recursive: true });
        fs.writeFileSync(path.join(dir, 'network_security_config.xml'), xml);
      }
      return mod;
    },
  ]);
}

function withIos(config, { domains, iosPins = true }) {
  return withInfoPlist(config, (mod) => {
    const ats = { ...mod.modResults.NSAppTransportSecurity };
    if (ats.NSAllowsArbitraryLoads) {
      throw new Error('with-capture-hardening: remove NSAllowsArbitraryLoads from ios.infoPlist');
    }
    delete ats.NSPinnedDomains;
    if (iosPins) {
      ats.NSPinnedDomains = Object.fromEntries(
        domains.map(({ domain, includeSubdomains = false, pins }) => [
          domain,
          {
            NSIncludesSubdomains: Boolean(includeSubdomains),
            NSPinnedCAIdentities: pins.map((pin) => ({ 'SPKI-SHA256-BASE64': pin })),
          },
        ])
      );
    }
    mod.modResults.NSAppTransportSecurity = ats;
    return mod;
  });
}

module.exports = function withCaptureHardening(config, props = {}) {
  validate(props);
  return withIos(withAndroid(config, props), props);
};
