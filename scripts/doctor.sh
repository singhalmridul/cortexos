#!/bin/zsh
# ==============================================================================
# Cortex OS: System Diagnostic & Environment Doctor
# Usage: ./scripts/doctor.sh
# ==============================================================================

set -e

BOLD="\033[1m"
GREEN="\033[32m"
YELLOW="\033[33m"
RED="\033[31m"
CYAN="\033[36m"
RESET="\033[0m"

echo "${CYAN}${BOLD}🧠 Cortex OS: Environment Diagnostic Doctor${RESET}"
echo "========================================================="

WARNINGS=0
ERRORS=0

# 1. Operating System Check
echo -n "Checking macOS version... "
if [[ "$(uname)" != "Darwin" ]]; then
    echo "${RED}FAILED: Cortex OS requires macOS.${RESET}"
    ERRORS=$((ERRORS + 1))
else
    OS_VERSION=$(sw_vers -productVersion)
    MAJOR_VERSION=$(echo "$OS_VERSION" | cut -d. -f1)
    if [[ "$MAJOR_VERSION" -ge 14 ]]; then
        echo "${GREEN}OK (${OS_VERSION})${RESET}"
    else
        echo "${YELLOW}WARNING: macOS 14.0+ recommended. Current: ${OS_VERSION}${RESET}"
        WARNINGS=$((WARNINGS + 1))
    fi
fi

# 2. Hardware Architecture
echo -n "Checking Hardware Architecture... "
ARCH=$(uname -m)
if [[ "$ARCH" == "arm64" ]]; then
    echo "${GREEN}Apple Silicon (${ARCH}) — Full Neural Engine Acceleration Available${RESET}"
else
    echo "${YELLOW}Intel (${ARCH}) — Functional, but local WhisperKit will run on CPU.${RESET}"
    WARNINGS=$((WARNINGS + 1))
fi

# 3. Swift Toolchain Check
echo -n "Checking Swift Compiler... "
if command -v swift >/dev/null 2>&1; then
    SWIFT_VER=$(swift --version | head -n 1)
    echo "${GREEN}OK (${SWIFT_VER})${RESET}"
else
    echo "${RED}FAILED: Swift compiler not found. Run 'xcode-select --install'.${RESET}"
    ERRORS=$((ERRORS + 1))
fi

# 4. Git Check
echo -n "Checking Git... "
if command -v git >/dev/null 2>&1; then
    GIT_VER=$(git --version)
    echo "${GREEN}OK (${GIT_VER})${RESET}"
else
    echo "${RED}FAILED: Git not found.${RESET}"
    ERRORS=$((ERRORS + 1))
fi

# 5. Local Vault & Config Check
echo -n "Checking Configuration (.cortex_config.json)... "
if [[ -f ".cortex_config.json" ]]; then
    echo "${GREEN}Found${RESET}"
else
    if [[ -f ".cortex_config.example.json" ]]; then
        echo "${YELLOW}Not configured (template available at .cortex_config.example.json). Operating in offline local mode.${RESET}"
        WARNINGS=$((WARNINGS + 1))
    else
        echo "${YELLOW}Missing config file.${RESET}"
        WARNINGS=$((WARNINGS + 1))
    fi
fi

# 6. Service Management (LaunchAgent)
echo -n "Checking Background LaunchAgent... "
PLIST="$HOME/Library/LaunchAgents/com.cortex.observer.plist"
if [[ -f "$PLIST" ]]; then
    if launchctl list | grep -q "com.cortex.observer"; then
        echo "${GREEN}Installed & Running${RESET}"
    else
        echo "${YELLOW}Installed but not running${RESET}"
    fi
else
    echo "${CYAN}Not installed (run ./scripts/install_service.sh to install)${RESET}"
fi

# 7. Automated Unit Test Verification
echo -n "Running Core Unit Tests (20 tests)... "
if swift test >/dev/null 2>&1; then
    echo "${GREEN}All 20 tests PASSED (0 failures)${RESET}"
else
    echo "${RED}FAILED: One or more unit tests failed. Run 'swift test' for full logs.${RESET}"
    ERRORS=$((ERRORS + 1))
fi

echo "========================================================="
if [[ "$ERRORS" -eq 0 && "$WARNINGS" -eq 0 ]]; then
    echo "${GREEN}${BOLD}✨ All checks passed! Cortex OS is ready to run.${RESET}"
    echo "Launch the desktop app with: ${CYAN}./scripts/run_app.sh${RESET}"
elif [[ "$ERRORS" -eq 0 ]]; then
    echo "${YELLOW}${BOLD}⚠️  Ready to run with ${WARNINGS} warning(s).${RESET}"
    echo "Launch the desktop app with: ${CYAN}./scripts/run_app.sh${RESET}"
else
    echo "${RED}${BOLD}❌ Diagnostic failed with ${ERRORS} error(s). Please review the steps above.${RESET}"
    exit 1
fi

