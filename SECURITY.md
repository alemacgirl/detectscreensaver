# Security Policy

## Supported Versions

This project is currently in active development. Security updates will be provided for the following versions:

| Version | Supported          |
| ------- | ------------------ |
| main    | :white_check_mark: |

## Security Considerations

### Permissions Required

This application requires the following system permissions to function:

- **Display Configuration Access**: The app uses Core Graphics APIs (`CGDisplaySetDisplayMode`) to change display refresh rates. This is a privileged operation that affects system-level display settings.
- **Distributed Notifications**: The app listens to system-wide screensaver notifications (`com.apple.screensaver.didstart` and `com.apple.screensaver.didstop`).

### Data Storage

The application stores minimal user data locally:

- **Display Selection Preferences**: The IDs of displays selected for throttling are stored in `NSUserDefaults` under the key `SelectedDisplayIDs`.
- **No Network Activity**: This application does not make any network connections or transmit any data externally.
- **No Personal Information**: The app does not collect, store, or transmit any personally identifiable information.

### Potential Security Impacts

Users should be aware of the following security considerations:

1. **Display Mode Changes**: The app modifies display settings when the screensaver activates/deactivates. Malicious modification of this app could potentially cause unintended display behavior.

2. **System Notifications**: The app relies on distributed notifications that are system-wide and could theoretically be spoofed by other applications with sufficient privileges.

3. **No Code Signing Verification**: This open-source project does not include built-in verification of code integrity. Users should only run builds from trusted sources.

## Reporting a Vulnerability

If you discover a security vulnerability in this project, please report it responsibly:

### Reporting Process

1. **Do Not** open a public GitHub issue for security vulnerabilities.

2. **Contact**: Send a detailed report to the project maintainer via:
   - GitHub Security Advisories (preferred): Use the "Security" tab in this repository
   - Direct email: Contact the repository owner through their GitHub profile

3. **Include in Your Report**:
   - Description of the vulnerability
   - Steps to reproduce the issue
   - Potential impact and attack scenarios
   - Suggested fixes (if any)
   - Your contact information for follow-up

### Response Timeline

- **Initial Response**: We aim to acknowledge receipt of vulnerability reports within 48 hours.
- **Status Updates**: We will provide status updates at least every 7 days until the issue is resolved.
- **Fix Timeline**: Critical vulnerabilities will be addressed as quickly as possible. We aim to release fixes within 30 days for high-severity issues.
- **Disclosure**: We follow responsible disclosure practices. Please allow us reasonable time to address the issue before public disclosure.

### What to Expect

- We will investigate all legitimate reports and work to fix confirmed vulnerabilities.
- Credit will be given to security researchers who report valid issues (unless you prefer to remain anonymous).
- We may ask for additional information or clarification during the investigation.

## Security Best Practices for Users

When using this application, consider the following security best practices:

1. **Build from Source**: For maximum security, build the application from source code you've reviewed rather than running pre-built binaries.

2. **Code Review**: This is a small codebase (single file). We encourage users to review the source code before running the application.

3. **Minimize Permissions**: The app requires only the permissions listed above. If prompted for additional system permissions, investigate why.

4. **Regular Updates**: Keep the application updated to the latest version to receive security fixes.

5. **Monitor Behavior**: The app logs its activities to the system console. You can monitor its behavior using Console.app by filtering for "detectscreensaver".

## Known Limitations

- The app uses deprecated Core Graphics APIs that may be removed in future macOS versions.
- Display mode switching may not work correctly on all display configurations.
- The app assumes that distributed notifications are authentic and does not verify their source.

## Acknowledgments

We appreciate the security research community's efforts to keep open-source software secure. Thank you to all researchers who responsibly disclose vulnerabilities.

---

*Last Updated: March 23, 2026*
