"""Copies the platform-independent sources into the Linux check package, stripping
SwiftData macros (the stub has no macro support) and wiring relationship inverses."""
import re, sys
from pathlib import Path

root, out = Path(sys.argv[1]), Path(sys.argv[2])
dirs = ["Models", "Services", "Utilities", "Persistence"]
skip = {"NotificationService.swift", "DockBadgeService.swift", "SystemActions.swift",
        "SignatureStore.swift", "MailComposer.swift", "ClipboardService.swift", "MapsLookupService.swift"}

INVERSE = '''var client: Client? {
        didSet {
            if let old = oldValue, old !== client { old.%(arr)s.removeAll { $0 === self } }
            if let client, !client.%(arr)s.contains(where: { $0 === self }) { client.%(arr)s.append(self) }
        }
    }'''

for d in dirs:
    for f in (root / "CashDesk" / d).rglob("*.swift"):
        if f.name in skip:
            continue
        s = f.read_text()
        models = re.findall(r"@Model\s+final class (\w+)", s)
        s = re.sub(r"@Model\s+final class", "final class", s)
        s = re.sub(r"@Attribute\([^)]*\)\s*", "", s)
        s = re.sub(r"@Relationship\([^)]*\)\s*", "", s)
        if f.name == "Activity.swift":
            s = s.replace("var client: Client?", INVERSE % {"arr": "activities"}, 1)
        if f.name == "Attachment.swift":
            s = s.replace("var client: Client?", INVERSE % {"arr": "attachments"}, 1)
        if f.name == "Payment.swift":
            s = s.replace("var client: Client?", INVERSE % {"arr": "payments"}, 1)
        for m in models:
            s += f"\nextension {m}: PersistentModel {{}}\n"
        if f.name == "Client.swift":
            s += "\nextension Client: CascadingModel { public var cascadedChildren: [any PersistentModel] { activities + payments + attachments } }\n"
        (out / "CashDesk" / f.name).write_text(s)

for f in (root / "CashDeskTests").rglob("*.swift"):
    (out / "CashDeskTests" / f.name).write_text(f.read_text())
