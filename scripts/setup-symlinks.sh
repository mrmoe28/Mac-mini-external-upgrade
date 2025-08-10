#!/bin/bash
# Mac Mini External Storage - Symbolic Links Setup Script
# This script automates the process of moving user directories to external storage
# and creating symbolic links for seamless integration.

set -e  # Exit on any error

# Configuration
EXTERNAL_DRIVE="/Volumes/MacStorage"
BACKUP_SUFFIX="_backup_$(date +%Y%m%d_%H%M%S)"
DRY_RUN=false
VERBOSE=false

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to show usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS] [DIRECTORIES]

Automates moving user directories to external storage and creating symbolic links.

OPTIONS:
    -d, --drive DRIVE       External drive mount point (default: /Volumes/MacStorage)
    -n, --dry-run          Show what would be done without making changes
    -v, --verbose          Show detailed output
    -h, --help             Show this help message

DIRECTORIES:
    documents              Move ~/Documents
    desktop                Move ~/Desktop  
    pictures               Move ~/Pictures
    movies                 Move ~/Movies
    music                  Move ~/Music
    downloads              Move ~/Downloads
    developer              Move ~/Developer (if exists)
    all                    Move all standard directories

EXAMPLES:
    $0 documents desktop   # Move only Documents and Desktop
    $0 all                 # Move all standard directories
    $0 -n documents        # Dry run for Documents only
    $0 -d /Volumes/MyDrive documents  # Use custom drive path

EOF
}

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if running as root (not recommended)
    if [[ $EUID -eq 0 ]]; then
        print_error "Do not run this script as root! Run as your normal user."
        exit 1
    fi
    
    # Check if external drive exists
    if [[ ! -d "$EXTERNAL_DRIVE" ]]; then
        print_error "External drive not found at: $EXTERNAL_DRIVE"
        print_error "Please ensure the drive is mounted and try again."
        exit 1
    fi
    
    # Check if external drive is writable
    if [[ ! -w "$EXTERNAL_DRIVE" ]]; then
        print_error "External drive is not writable: $EXTERNAL_DRIVE"
        print_error "Check permissions and try again."
        exit 1
    fi
    
    # Check available space
    local available=$(df -B 1G "$EXTERNAL_DRIVE" | tail -1 | awk '{print $4}')
    local home_size=$(du -sg ~ | awk '{print $1}')
    
    if [[ $available -lt $((home_size / 2)) ]]; then
        print_warning "External drive may not have enough space!"
        print_warning "Available: ${available}GB, Home directory size: ${home_size}GB"
        read -p "Continue anyway? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
    
    print_success "Prerequisites check passed"
}

# Function to create directory structure on external drive
create_external_structure() {
    print_status "Creating directory structure on external drive..."
    
    local dirs=(
        "UserData"
        "UserData/Documents"
        "UserData/Desktop"
        "UserData/Pictures" 
        "UserData/Movies"
        "UserData/Music"
        "UserData/Downloads"
        "UserData/Developer"
        "AppData"
        "AppData/Libraries"
        "AppData/Caches"
    )
    
    for dir in "${dirs[@]}"; do
        local full_path="$EXTERNAL_DRIVE/$dir"
        if [[ $DRY_RUN == true ]]; then
            echo "Would create: $full_path"
        else
            mkdir -p "$full_path"
            if [[ $VERBOSE == true ]]; then
                print_status "Created directory: $full_path"
            fi
        fi
    done
    
    print_success "Directory structure created"
}

# Function to backup and move directory
move_directory() {
    local source="$1"
    local target="$2"
    local name="$3"
    
    if [[ ! -d "$source" ]]; then
        print_warning "Source directory does not exist: $source"
        return 0
    fi
    
    print_status "Processing $name directory..."
    
    # Create backup
    local backup_path="${source}${BACKUP_SUFFIX}"
    if [[ $DRY_RUN == true ]]; then
        echo "Would backup $source to $backup_path"
        echo "Would move $source to $target"
        echo "Would create symlink: $source -> $target"
    else
        if [[ $VERBOSE == true ]]; then
            print_status "Creating backup: $backup_path"
        fi
        cp -R "$source" "$backup_path"
        
        if [[ $VERBOSE == true ]]; then
            print_status "Moving $source to $target"
        fi
        mv "$source" "$target"
        
        if [[ $VERBOSE == true ]]; then
            print_status "Creating symbolic link"
        fi
        ln -s "$target" "$source"
        
        # Verify the symlink works
        if [[ -L "$source" && -d "$target" ]]; then
            print_success "Successfully configured $name"
        else
            print_error "Failed to configure $name"
            return 1
        fi
    fi
}

# Function to process individual directories
process_directory() {
    local dir_type="$1"
    
    case "$dir_type" in
        documents)
            move_directory "$HOME/Documents" "$EXTERNAL_DRIVE/UserData/Documents" "Documents"
            ;;
        desktop)
            move_directory "$HOME/Desktop" "$EXTERNAL_DRIVE/UserData/Desktop" "Desktop"
            ;;
        pictures)
            move_directory "$HOME/Pictures" "$EXTERNAL_DRIVE/UserData/Pictures" "Pictures"
            ;;
        movies)
            move_directory "$HOME/Movies" "$EXTERNAL_DRIVE/UserData/Movies" "Movies"
            ;;
        music)
            move_directory "$HOME/Music" "$EXTERNAL_DRIVE/UserData/Music" "Music"
            ;;
        downloads)
            move_directory "$HOME/Downloads" "$EXTERNAL_DRIVE/UserData/Downloads" "Downloads"
            ;;
        developer)
            if [[ -d "$HOME/Developer" ]]; then
                move_directory "$HOME/Developer" "$EXTERNAL_DRIVE/UserData/Developer" "Developer"
            else
                print_warning "Developer directory not found, skipping"
            fi
            ;;
        all)
            process_directory documents
            process_directory desktop
            process_directory pictures
            process_directory movies
            process_directory music
            process_directory downloads
            process_directory developer
            ;;
        *)
            print_error "Unknown directory type: $dir_type"
            exit 1
            ;;
    esac
}

# Function to set proper permissions
set_permissions() {
    print_status "Setting proper permissions..."
    
    if [[ $DRY_RUN == true ]]; then
        echo "Would set ownership: chown -R $(whoami):staff $EXTERNAL_DRIVE/UserData"
        echo "Would set permissions: chmod -R 755 $EXTERNAL_DRIVE/UserData"
    else
        chown -R "$(whoami):staff" "$EXTERNAL_DRIVE/UserData"
        chmod -R 755 "$EXTERNAL_DRIVE/UserData"
        print_success "Permissions set correctly"
    fi
}

# Function to verify setup
verify_setup() {
    print_status "Verifying setup..."
    
    local errors=0
    
    for dir in Documents Desktop Pictures Movies Music Downloads Developer; do
        local home_path="$HOME/$dir"
        local external_path="$EXTERNAL_DRIVE/UserData/$dir"
        
        if [[ -L "$home_path" ]]; then
            if [[ -d "$external_path" ]]; then
                if [[ $VERBOSE == true ]]; then
                    print_success "$dir: Symlink OK, Target OK"
                fi
            else
                print_error "$dir: Symlink exists but target missing"
                ((errors++))
            fi
        elif [[ -d "$home_path" && ! -d "$external_path" ]]; then
            # Directory not processed (probably not requested)
            continue
        fi
    done
    
    if [[ $errors -eq 0 ]]; then
        print_success "All configured directories verified successfully"
    else
        print_error "Found $errors errors during verification"
        return 1
    fi
}

# Function to show summary
show_summary() {
    print_status "Setup Summary:"
    echo
    echo "External Drive: $EXTERNAL_DRIVE"
    echo "Backup Suffix: $BACKUP_SUFFIX"
    echo
    echo "Configured symbolic links:"
    
    for dir in Documents Desktop Pictures Movies Music Downloads Developer; do
        local home_path="$HOME/$dir"
        if [[ -L "$home_path" ]]; then
            echo "  $dir: $home_path -> $(readlink "$home_path")"
        fi
    done
    
    echo
    print_success "Setup completed successfully!"
    echo
    echo "Next steps:"
    echo "1. Test opening applications that use moved directories"
    echo "2. Configure auto-mount in System Settings > General > Login Items"
    echo "3. Remove backup directories after confirming everything works:"
    echo "   rm -rf $HOME/*$BACKUP_SUFFIX"
}

# Main function
main() {
    local directories=()
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -d|--drive)
                EXTERNAL_DRIVE="$2"
                shift 2
                ;;
            -n|--dry-run)
                DRY_RUN=true
                shift
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            -*)
                print_error "Unknown option: $1"
                usage
                exit 1
                ;;
            *)
                directories+=("$1")
                shift
                ;;
        esac
    done
    
    # Check if any directories specified
    if [[ ${#directories[@]} -eq 0 ]]; then
        print_error "No directories specified!"
        usage
        exit 1
    fi
    
    # Show configuration
    echo "Mac Mini External Storage Setup"
    echo "==============================="
    echo "External Drive: $EXTERNAL_DRIVE"
    echo "Dry Run: $DRY_RUN"
    echo "Verbose: $VERBOSE"
    echo "Directories: ${directories[*]}"
    echo
    
    if [[ $DRY_RUN == false ]]; then
        print_warning "This script will modify your file system!"
        print_warning "Make sure you have a complete backup before proceeding."
        read -p "Continue? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 0
        fi
    fi
    
    # Execute setup steps
    check_prerequisites
    create_external_structure
    
    # Process each requested directory
    for dir in "${directories[@]}"; do
        process_directory "$dir"
    done
    
    if [[ $DRY_RUN == false ]]; then
        set_permissions
        verify_setup
        show_summary
    else
        print_status "Dry run completed. No changes were made."
    fi
}

# Run main function with all arguments
main "$@"