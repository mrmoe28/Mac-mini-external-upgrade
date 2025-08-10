#!/bin/bash
# Mac Mini External Storage - Auto-Mount Setup Script  
# This script configures automatic mounting of external drives at startup/login

set -e

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLIST_DIR="$HOME/Library/LaunchAgents"
SERVICE_NAME="com.user.external-storage-mount"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Function to show usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS] COMMAND

Configure automatic mounting of external drives for Mac Mini storage integration.

COMMANDS:
    setup [DRIVE]          Set up auto-mount for drive (default: detect)
    remove                 Remove auto-mount configuration
    status                 Show current auto-mount status  
    test                   Test mount configuration
    gui-setup             Open System Settings for manual configuration

OPTIONS:
    -v, --verbose         Show detailed output
    -h, --help           Show this help message

EXAMPLES:
    $0 setup                    # Auto-detect and setup external drive
    $0 setup /dev/disk2s1       # Setup specific disk identifier  
    $0 gui-setup               # Open System Settings for manual setup
    $0 status                  # Check current configuration

EOF
}

# Function to detect external drives
detect_external_drives() {
    print_status "Detecting external drives..."
    
    # Get list of external drives
    local external_drives=()
    while IFS= read -r line; do
        if [[ $line =~ ^/dev/disk[0-9]+s[0-9]+ ]] && [[ $line =~ External ]]; then
            local device=$(echo "$line" | awk '{print $1}')
            local mount_point=$(diskutil info "$device" 2>/dev/null | grep "Mount Point" | cut -d: -f2 | xargs)
            if [[ -n "$mount_point" && "$mount_point" != "Not applicable" ]]; then
                external_drives+=("$device:$mount_point")
            fi
        fi
    done < <(diskutil list -plist | plutil -convert json -o - - | jq -r '.AllDisksAndPartitions[] | select(.Content == "External") // empty | .APFSVolumes[]? // .Partitions[]? | select(.MountPoint) | "/dev/\(.DeviceIdentifier) \(.MountPoint)"')
    
    if [[ ${#external_drives[@]} -eq 0 ]]; then
        # Fallback method
        while IFS= read -r device; do
            local info=$(diskutil info "$device" 2>/dev/null | grep -E "(Mount Point|Protocol)" | head -2)
            local mount_point=$(echo "$info" | grep "Mount Point" | cut -d: -f2 | xargs)
            local protocol=$(echo "$info" | grep "Protocol" | cut -d: -f2 | xargs)
            
            if [[ -n "$mount_point" && "$mount_point" != "Not applicable" ]] && 
               [[ "$protocol" =~ (USB|Thunderbolt) ]]; then
                external_drives+=("$device:$mount_point")
            fi
        done < <(diskutil list | grep -E "^   [0-9]:" | awk '{print $2}')
    fi
    
    if [[ ${#external_drives[@]} -eq 0 ]]; then
        print_error "No external drives detected!"
        print_error "Please ensure your external drive is connected and mounted."
        exit 1
    fi
    
    echo "Detected external drives:"
    for i in "${!external_drives[@]}"; do
        local device=$(echo "${external_drives[$i]}" | cut -d: -f1)
        local mount_point=$(echo "${external_drives[$i]}" | cut -d: -f2)
        echo "  $((i+1)). $device -> $mount_point"
    done
    
    if [[ ${#external_drives[@]} -eq 1 ]]; then
        echo "${external_drives[0]}"
    else
        echo
        read -p "Select drive (1-${#external_drives[@]}): " -n 1 -r selection
        echo
        if [[ $selection -ge 1 && $selection -le ${#external_drives[@]} ]]; then
            echo "${external_drives[$((selection-1))]}"
        else
            print_error "Invalid selection"
            exit 1
        fi
    fi
}

# Function to create LaunchAgent plist
create_launch_agent() {
    local device="$1"
    local mount_point="$2"
    
    print_status "Creating LaunchAgent configuration..."
    
    # Create LaunchAgents directory if it doesn't exist
    mkdir -p "$PLIST_DIR"
    
    # Create plist file
    local plist_file="$PLIST_DIR/${SERVICE_NAME}.plist"
    
    cat > "$plist_file" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${SERVICE_NAME}</string>
    
    <key>ProgramArguments</key>
    <array>
        <string>/usr/sbin/diskutil</string>
        <string>mount</string>
        <string>${device}</string>
    </array>
    
    <key>RunAtLoad</key>
    <true/>
    
    <key>KeepAlive</key>
    <dict>
        <key>PathState</key>
        <dict>
            <string>${mount_point}</string>
            <false/>
        </dict>
    </dict>
    
    <key>StartInterval</key>
    <integer>30</integer>
    
    <key>StandardOutPath</key>
    <string>/tmp/${SERVICE_NAME}.out</string>
    
    <key>StandardErrorPath</key>
    <string>/tmp/${SERVICE_NAME}.err</string>
</dict>
</plist>
EOF

    print_success "Created LaunchAgent: $plist_file"
}

# Function to create mount verification script
create_mount_script() {
    local device="$1" 
    local mount_point="$2"
    
    local script_file="$HOME/Library/Scripts/mount-external-storage.sh"
    mkdir -p "$HOME/Library/Scripts"
    
    cat > "$script_file" << EOF
#!/bin/bash
# Auto-generated mount script for external storage
# Device: $device
# Mount Point: $mount_point

DEVICE="$device"
MOUNT_POINT="$mount_point"
LOG_FILE="/tmp/external-storage-mount.log"

log_message() {
    echo "\$(date): \$1" >> "\$LOG_FILE"
}

# Check if already mounted
if [ -d "\$MOUNT_POINT" ] && mount | grep -q "\$DEVICE"; then
    log_message "Drive already mounted at \$MOUNT_POINT"
    exit 0
fi

# Attempt to mount
log_message "Attempting to mount \$DEVICE"
if diskutil mount "\$DEVICE" >> "\$LOG_FILE" 2>&1; then
    log_message "Successfully mounted \$DEVICE at \$MOUNT_POINT"
    
    # Wait a moment for mount to complete
    sleep 2
    
    # Verify symbolic links still work
    for link in "\$HOME/Documents" "\$HOME/Desktop" "\$HOME/Pictures"; do
        if [ -L "\$link" ] && [ ! -e "\$link" ]; then
            log_message "WARNING: Broken symbolic link detected: \$link"
        fi
    done
    
else
    log_message "ERROR: Failed to mount \$DEVICE"
    exit 1
fi
EOF

    chmod +x "$script_file"
    print_success "Created mount script: $script_file"
}

# Function to setup auto-mount
setup_auto_mount() {
    local target_device="$1"
    local drive_info
    
    if [[ -z "$target_device" ]]; then
        drive_info=$(detect_external_drives)
    else
        # Validate provided device
        if ! diskutil info "$target_device" > /dev/null 2>&1; then
            print_error "Invalid device: $target_device"
            exit 1
        fi
        local mount_point=$(diskutil info "$target_device" | grep "Mount Point" | cut -d: -f2 | xargs)
        drive_info="$target_device:$mount_point"
    fi
    
    local device=$(echo "$drive_info" | cut -d: -f1)
    local mount_point=$(echo "$drive_info" | cut -d: -f2)
    
    print_status "Setting up auto-mount for:"
    print_status "  Device: $device"  
    print_status "  Mount Point: $mount_point"
    
    # Remove existing configuration
    remove_auto_mount silent
    
    # Create new configuration
    create_launch_agent "$device" "$mount_point"
    create_mount_script "$device" "$mount_point"
    
    # Load the LaunchAgent
    local plist_file="$PLIST_DIR/${SERVICE_NAME}.plist"
    if launchctl load "$plist_file" 2>/dev/null; then
        print_success "LaunchAgent loaded successfully"
    else
        print_warning "Failed to load LaunchAgent (may require logout/login)"
    fi
    
    print_success "Auto-mount setup completed!"
    print_status "The drive will now mount automatically at startup."
    
    # Show additional GUI setup instructions
    echo
    print_status "For additional reliability, also configure in System Settings:"
    print_status "1. Open System Settings > General > Login Items"
    print_status "2. Click '+' and select your external drive volume"
    print_status "3. Optionally check 'Hide' to prevent Finder window opening"
}

# Function to remove auto-mount configuration
remove_auto_mount() {
    local silent="$1"
    
    [[ "$silent" != "silent" ]] && print_status "Removing auto-mount configuration..."
    
    # Unload LaunchAgent
    local plist_file="$PLIST_DIR/${SERVICE_NAME}.plist"
    if [[ -f "$plist_file" ]]; then
        launchctl unload "$plist_file" 2>/dev/null || true
        rm "$plist_file"
        [[ "$silent" != "silent" ]] && print_success "Removed LaunchAgent"
    fi
    
    # Remove mount script
    local script_file="$HOME/Library/Scripts/mount-external-storage.sh"
    if [[ -f "$script_file" ]]; then
        rm "$script_file"
        [[ "$silent" != "silent" ]] && print_success "Removed mount script"
    fi
    
    # Clean up log files
    rm -f /tmp/${SERVICE_NAME}.out /tmp/${SERVICE_NAME}.err /tmp/external-storage-mount.log
    
    [[ "$silent" != "silent" ]] && print_success "Auto-mount configuration removed"
}

# Function to show status
show_status() {
    print_status "Auto-mount configuration status:"
    echo
    
    local plist_file="$PLIST_DIR/${SERVICE_NAME}.plist"
    
    if [[ -f "$plist_file" ]]; then
        print_success "LaunchAgent configured: $plist_file"
        
        # Check if loaded
        if launchctl list | grep -q "$SERVICE_NAME"; then
            print_success "LaunchAgent is loaded and active"
        else
            print_warning "LaunchAgent exists but is not loaded"
        fi
        
        # Show configured device
        local device=$(grep -A1 "mount" "$plist_file" | tail -1 | sed 's/.*<string>\(.*\)<\/string>.*/\1/')
        print_status "Configured device: $device"
        
        # Check if device is currently mounted
        if mount | grep -q "$device"; then
            local mount_point=$(mount | grep "$device" | awk '{print $3}')
            print_success "Device currently mounted at: $mount_point"
        else
            print_warning "Device is not currently mounted"
        fi
        
    else
        print_warning "No LaunchAgent configuration found"
    fi
    
    # Check System Settings configuration
    echo
    print_status "System Settings Login Items:"
    print_status "Check System Settings > General > Login Items for additional configuration"
    
    # Show recent log entries
    if [[ -f "/tmp/external-storage-mount.log" ]]; then
        echo
        print_status "Recent mount activity:"
        tail -5 "/tmp/external-storage-mount.log" 2>/dev/null || echo "No recent activity"
    fi
}

# Function to test mount configuration
test_mount() {
    print_status "Testing mount configuration..."
    
    local plist_file="$PLIST_DIR/${SERVICE_NAME}.plist"
    
    if [[ ! -f "$plist_file" ]]; then
        print_error "No auto-mount configuration found!"
        print_error "Run '$0 setup' first"
        exit 1
    fi
    
    # Extract device from plist
    local device=$(grep -A1 "mount" "$plist_file" | tail -1 | sed 's/.*<string>\(.*\)<\/string>.*/\1/')
    
    print_status "Testing device: $device"
    
    # Check if device exists
    if ! diskutil info "$device" > /dev/null 2>&1; then
        print_error "Device not found or not connected: $device"
        exit 1
    fi
    
    # Unmount if currently mounted (for testing)
    if mount | grep -q "$device"; then
        print_status "Unmounting device for test..."
        diskutil unmount "$device" || true
        sleep 1
    fi
    
    # Test mount
    print_status "Attempting to mount..."
    if diskutil mount "$device"; then
        print_success "Mount test successful!"
        
        # Check mount point
        local mount_point=$(diskutil info "$device" | grep "Mount Point" | cut -d: -f2 | xargs)
        print_success "Mounted at: $mount_point"
        
        # Test symbolic links if they exist
        local broken_links=()
        for link in "$HOME/Documents" "$HOME/Desktop" "$HOME/Pictures" "$HOME/Movies" "$HOME/Music"; do
            if [[ -L "$link" ]]; then
                if [[ -e "$link" ]]; then
                    print_success "Symbolic link OK: $link"
                else
                    print_error "Broken symbolic link: $link"
                    broken_links+=("$link")
                fi
            fi
        done
        
        if [[ ${#broken_links[@]} -gt 0 ]]; then
            print_error "Found ${#broken_links[@]} broken symbolic links"
            exit 1
        else
            print_success "All symbolic links working correctly"
        fi
        
    else
        print_error "Mount test failed!"
        exit 1
    fi
}

# Function to open System Settings for GUI setup  
gui_setup() {
    print_status "Opening System Settings for manual configuration..."
    print_status "Navigate to: General > Login Items"
    print_status "Click '+' and select your external drive volume"
    
    # Try to open System Settings directly to Login Items
    if command -v osascript >/dev/null 2>&1; then
        osascript << EOF
tell application "System Settings"
    activate
    delay 1
    reveal pane id "com.apple.LoginItems-Settings.extension"
end tell
EOF
    else
        open "x-apple.systempreferences:com.apple.LoginItems-Settings.extension" 2>/dev/null || \
        open "/System/Applications/System Settings.app"
    fi
}

# Main function
main() {
    local verbose=false
    local command=""
    local device=""
    
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -v|--verbose)
                verbose=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            setup|remove|status|test|gui-setup)
                command="$1"
                shift
                ;;
            /dev/disk*)
                device="$1"
                shift
                ;;
            *)
                print_error "Unknown argument: $1"
                usage
                exit 1
                ;;
        esac
    done
    
    if [[ -z "$command" ]]; then
        print_error "No command specified!"
        usage
        exit 1
    fi
    
    echo "Mac Mini External Storage - Auto-Mount Setup"
    echo "============================================="
    
    case "$command" in
        setup)
            setup_auto_mount "$device"
            ;;
        remove)
            remove_auto_mount
            ;;
        status)
            show_status
            ;;
        test)
            test_mount
            ;;
        gui-setup)
            gui_setup
            ;;
    esac
}

main "$@"