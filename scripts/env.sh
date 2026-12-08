# Source me: makes SwiftPM find open62541 built by Conan.
_root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
export PKG_CONFIG_PATH="$_root/.conan${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
unset _root
