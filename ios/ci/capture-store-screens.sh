#!/usr/bin/env bash
set -euo pipefail
: "${STORE_OWNER_PASSWORD:?}" "${STORE_WORKER_PASSWORD:?}"
export -n STORE_OWNER_PASSWORD STORE_WORKER_PASSWORD
cd "$(dirname "$0")/.."

python3 - <<'PY'
from pathlib import Path
path = Path("TimbratriceRS/PortalViewController.swift")
source = path.read_text()
needle = "        configuration.websiteDataStore = .default()"
assert source.count(needle) == 1
source = source.replace(needle, needle + r'''

        // Simulator capture only. The settings are supplied at runtime by the fixture runner.
        let env = ProcessInfo.processInfo.environment
        if let role = env["STORE_SCREEN_ROLE"], let password = env["STORE_SCREEN_PASSWORD"] {
            let parameters = ["role": role, "password": password]
            let data = try! JSONSerialization.data(withJSONObject: parameters)
            let json = String(decoding: data, as: UTF8.self)
            let script = #"""
                if (location.origin === 'https://timbratrice-rs-v1.web.app') {
                  const input = \#(json);
                  const employee = input.role === 'employee';
                  const email = (employee ? 'app-review-employee' : 'app-review-owner') + '@timbratrice-rs-v1.web.app';
                  const page = location.pathname;
                  const login = employee ? '/login_dipendente.html' : '/login_registrazione_Azienda.html';
                  if (page === '/app/' || page === '/app/index.html') {
                    location.href = login + '?app=1';
                  } else {
                    const timer = setInterval(() => {
                      if (document.readyState !== 'complete') return;
                      if (page === login) {
                        const form = employee ? document.querySelector('#login-dipendente-form') : null;
                        const emailField = document.getElementById(employee ? 'email-dipendente' : 'email');
                        const passwordField = document.getElementById(employee ? 'password-dipendente' : 'password');
                        const button = employee ? form?.querySelector('[type=submit]') : document.querySelector('#btn-login');
                        if (!emailField || !passwordField || !button) return;
                        clearInterval(timer);
                        emailField.value = email;
                        passwordField.value = input.password;
                        button.click();
                      } else if (page === '/condizioni_titolare.html') {
                        const form = document.getElementById('owner-usage-form');
                        if (!form || form.hidden) return;
                        clearInterval(timer);
                        form.elements.accepted.checked = true;
                        form.requestSubmit();
                      } else {
                        const ready = employee
                          ? page === '/timbratura.html' && document.querySelector('#punch') && document.querySelector('#workspace h2')?.textContent === 'Le tue timbrature'
                          : page === '/portale_titolare.html' && document.querySelector('#hours-panel') && document.querySelector('#employee-select option');
                        if (page === '/portale_titolare.html' && input.role === 'account') {
                          clearInterval(timer);
                          location.href = '/account.html';
                          return;
                        }
                        if (ready || (input.role === 'account' && page === '/account.html' && document.getElementById('company-export')?.hidden === false)) {
                          clearInterval(timer);
                          window.webkit.messageHandlers.storeCapture.postMessage(input.role);
                        }
                      }
                    }, 300);
                  }
                }
                """#
            configuration.userContentController.add(StoreCaptureHandler(), name: "storeCapture")
            configuration.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
''') + r'''

@MainActor
private final class StoreCaptureHandler: NSObject, WKScriptMessageHandler {
    func userContentController(_ contentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame,
              let role = message.body as? String, ["employee", "owner", "account"].contains(role) else { return }
        FileManager.default.createFile(atPath: FileManager.default.temporaryDirectory.appendingPathComponent("store-capture-" + role).path, contents: nil)
    }
}
'''
path.write_text(source)

spec = Path("project.yml")
text = spec.read_text()
first = text.index("packages:\n")
target_start = text.index("  TimbratriceRSAppStore:\n", first)
target_end = text.index("  TimbratriceRSTests:\n", target_start)
scheme_start = text.index("schemes:\n", target_end)
scheme_end = text.index("  TimbratriceRS:\n", scheme_start)
spec.write_text(text[:first] + "targets:\n" + text[target_start:target_end] + text[scheme_start:scheme_end])
PY

tool_dir="$RUNNER_TEMP/xcodegen-independent"
mkdir -p "$tool_dir"
archive="$tool_dir/xcodegen.zip"
curl -fLSs --retry 2 --max-time 60 https://github.com/yonaskolb/XcodeGen/releases/download/2.46.0/xcodegen.zip -o "$archive"
printf "%s  %s\n" 4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806 "$archive" | shasum -a 256 -c
ditto -x -k "$archive" "$tool_dir"
"$tool_dir/xcodegen/bin/xcodegen" generate
simulator="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
for model in ["iPhone 16 Pro", "iPhone 15 Pro", "iPhone 17 Pro"]:
    for runtime in sorted(reversed(list(devices)), key=lambda name: ".iOS-18-" not in name):
        for phone in devices[runtime]:
            if phone.get("isAvailable") and phone["name"] == model:
                print(phone["udid"])
                sys.exit(0)
raise SystemExit("No App Store-sized iPhone found")
')"
xcrun simctl boot "$simulator" 2>/dev/null || true
echo "Building the store-only iPhone simulator target"
xcodebuild -quiet build -project TimbratriceRS.xcodeproj -scheme TimbratriceRSAppStore -configuration Release -destination "platform=iOS Simulator,id=$simulator" -derivedDataPath "$RUNNER_TEMP/StoreCapture" CODE_SIGNING_ALLOWED=NO >"$RUNNER_TEMP/capture-build.txt" || { tail -n 40 "$RUNNER_TEMP/capture-build.txt"; exit 1; }

echo "Starting the simulator to capture the real portals"
xcrun simctl bootstatus "$simulator" -b
xcrun simctl status_bar "$simulator" override --time '9:41' || true

bundle=it.rsautomation.timbratrice.ios
app="$RUNNER_TEMP/StoreCapture/Build/Products/Release-iphonesimulator/TimbratriceRS.app"
output="$RUNNER_TEMP/TimbratriceStoreScreens"
mkdir -p "$output"
for role in employee account owner; do
    xcrun simctl terminate "$simulator" "$bundle" 2>/dev/null || true
    xcrun simctl uninstall "$simulator" "$bundle" 2>/dev/null || true
    xcrun simctl install "$simulator" "$app"
    password="$STORE_OWNER_PASSWORD"
    if [[ "$role" == employee ]]; then password="$STORE_WORKER_PASSWORD"; fi
    SIMCTL_CHILD_STORE_SCREEN_ROLE="$role" SIMCTL_CHILD_STORE_SCREEN_PASSWORD="$password" xcrun simctl launch "$simulator" "$bundle"
    unset password
    container="$(xcrun simctl get_app_container "$simulator" "$bundle" data)"
    marker="$container/tmp/store-capture-$role"
    for ((attempt=0;attempt<55;attempt++)); do
        if [[ -f "$marker" ]]; then break; fi
        sleep 1
    done
    if [[ ! -f "$marker" ]]; then echo "Portal did not render for $role"; continue; fi
    sleep 2
    xcrun simctl io "$simulator" screenshot "$output/$role.png"
done
