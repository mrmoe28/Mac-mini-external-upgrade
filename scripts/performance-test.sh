#!/bin/bash
# Mac Mini External Storage - Performance Testing Script
# This script benchmarks storage performance and provides optimization recommendations

set -e

# Configuration
TEST_SIZE_MB=1024
TEST_DIR_INTERNAL="$HOME/Desktop"
TEST_DIR_EXTERNAL="/Volumes/MacStorage"
OUTPUT_FILE="$HOME/Desktop/storage_performance_$(date +%Y%m%d_%H%M%S).txt"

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

usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Performance testing tool for Mac Mini external storage integration.

OPTIONS:
    -s, --size SIZE       Test file size in MB (default: 1024)
    -i, --internal PATH   Internal storage test path (default: ~/Desktop)
    -e, --external PATH   External storage test path (default: /Volumes/MacStorage)
    -o, --output FILE     Output file for results (default: ~/Desktop/storage_performance_*.txt)
    -q, --quick          Quick test mode (smaller files, faster execution)
    -v, --verbose        Show detailed output
    -h, --help           Show this help message

EXAMPLES:
    $0                   # Run standard performance test
    $0 -q               # Quick test mode
    $0 -s 2048          # Test with 2GB files
    $0 -e /Volumes/MyDrive  # Use custom external drive path

EOF
}

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check internal directory
    if [[ ! -d "$TEST_DIR_INTERNAL" ]]; then
        print_error "Internal test directory not found: $TEST_DIR_INTERNAL"
        exit 1
    fi
    
    # Check external directory
    if [[ ! -d "$TEST_DIR_EXTERNAL" ]]; then
        print_error "External test directory not found: $TEST_DIR_EXTERNAL"
        print_error "Please ensure external drive is mounted"
        exit 1
    fi
    
    # Check available space
    local internal_space=$(df -m "$TEST_DIR_INTERNAL" | tail -1 | awk '{print $4}')
    local external_space=$(df -m "$TEST_DIR_EXTERNAL" | tail -1 | awk '{print $4}')
    
    if [[ $internal_space -lt $((TEST_SIZE_MB * 2)) ]]; then
        print_error "Insufficient space on internal drive: ${internal_space}MB available, ${TEST_SIZE_MB}MB needed"
        exit 1
    fi
    
    if [[ $external_space -lt $((TEST_SIZE_MB * 2)) ]]; then
        print_error "Insufficient space on external drive: ${external_space}MB available, ${TEST_SIZE_MB}MB needed"
        exit 1
    fi
    
    print_success "Prerequisites check passed"
}

# Function to get system information
get_system_info() {
    print_status "Gathering system information..."
    
    local info=""
    info+="System Information\n"
    info+="==================\n"
    info+="Date: $(date)\n"
    info+="macOS Version: $(sw_vers -productVersion)\n"
    info+="Mac Model: $(sysctl -n hw.model)\n"
    info+="CPU: $(sysctl -n machdep.cpu.brand_string)\n"
    info+="Memory: $(echo $(($(sysctl -n hw.memsize) / 1024 / 1024 / 1024)))GB\n"
    info+="\n"
    
    info+="Storage Configuration\n"
    info+="====================\n"
    info+="Internal Test Path: $TEST_DIR_INTERNAL\n"
    info+="External Test Path: $TEST_DIR_EXTERNAL\n"
    info+="Test File Size: ${TEST_SIZE_MB}MB\n"
    info+="\n"
    
    # Get drive information
    local internal_disk=$(df "$TEST_DIR_INTERNAL" | tail -1 | awk '{print $1}')
    local external_disk=$(df "$TEST_DIR_EXTERNAL" | tail -1 | awk '{print $1}')
    
    info+="Internal Drive Info:\n"
    info+="$(diskutil info "$internal_disk" | grep -E "(Device Node|Protocol|Solid State|File System)" | sed 's/^/  /')\n"
    info+="\n"
    
    info+="External Drive Info:\n" 
    info+="$(diskutil info "$external_disk" | grep -E "(Device Node|Protocol|Solid State|File System|Connection Type)" | sed 's/^/  /')\n"
    info+="\n"
    
    echo -e "$info"
    echo -e "$info" > "$OUTPUT_FILE"
}

# Function to perform sequential read test
test_sequential_read() {
    local test_path="$1"
    local test_name="$2"
    
    print_status "Testing sequential read performance: $test_name"
    
    local test_file="$test_path/perf_test_read_${TEST_SIZE_MB}MB.tmp"
    
    # Create test file
    dd if=/dev/zero of="$test_file" bs=1m count="$TEST_SIZE_MB" 2>/dev/null
    
    # Clear caches
    sudo purge 2>/dev/null || true
    sync
    
    # Perform read test
    local start_time=$(date +%s.%N)
    dd if="$test_file" of=/dev/null bs=1m 2>/dev/null
    local end_time=$(date +%s.%N)
    
    # Calculate performance
    local duration=$(echo "$end_time - $start_time" | bc)
    local speed=$(echo "scale=2; $TEST_SIZE_MB / $duration" | bc)
    
    print_success "Sequential Read ($test_name): ${speed} MB/s"
    
    # Clean up
    rm "$test_file"
    
    echo "$speed"
}

# Function to perform sequential write test
test_sequential_write() {
    local test_path="$1"
    local test_name="$2"
    
    print_status "Testing sequential write performance: $test_name"
    
    local test_file="$test_path/perf_test_write_${TEST_SIZE_MB}MB.tmp"
    
    # Clear caches
    sudo purge 2>/dev/null || true
    sync
    
    # Perform write test
    local start_time=$(date +%s.%N)
    dd if=/dev/zero of="$test_file" bs=1m count="$TEST_SIZE_MB" 2>/dev/null
    sync
    local end_time=$(date +%s.%N)
    
    # Calculate performance
    local duration=$(echo "$end_time - $start_time" | bc)
    local speed=$(echo "scale=2; $TEST_SIZE_MB / $duration" | bc)
    
    print_success "Sequential Write ($test_name): ${speed} MB/s"
    
    # Clean up
    rm "$test_file"
    
    echo "$speed"
}

# Function to perform random I/O test
test_random_io() {
    local test_path="$1"
    local test_name="$2"
    
    print_status "Testing random I/O performance: $test_name"
    
    local test_file="$test_path/perf_test_random_${TEST_SIZE_MB}MB.tmp"
    
    # Create test file
    dd if=/dev/zero of="$test_file" bs=1m count="$TEST_SIZE_MB" 2>/dev/null
    
    # Clear caches
    sudo purge 2>/dev/null || true
    sync
    
    # Perform random read test using built-in tools
    local start_time=$(date +%s.%N)
    
    # Simulate random access by reading small chunks from random positions
    for i in {1..100}; do
        local offset=$((RANDOM % (TEST_SIZE_MB - 1)))
        dd if="$test_file" of=/dev/null bs=1m count=1 skip="$offset" 2>/dev/null
    done
    
    local end_time=$(date +%s.%N)
    
    # Calculate performance (rough estimate)
    local duration=$(echo "$end_time - $start_time" | bc)
    local speed=$(echo "scale=2; 100 / $duration" | bc)
    
    print_success "Random I/O ($test_name): ${speed} operations/s"
    
    # Clean up
    rm "$test_file"
    
    echo "$speed"
}

# Function to test file operations
test_file_operations() {
    local test_path="$1"
    local test_name="$2"
    
    print_status "Testing file operations performance: $test_name"
    
    local test_dir="$test_path/perf_test_fileops_$$"
    mkdir -p "$test_dir"
    
    # Test file creation
    local start_time=$(date +%s.%N)
    for i in {1..1000}; do
        echo "test file $i" > "$test_dir/file_$i.txt"
    done
    local end_time=$(date +%s.%N)
    local create_time=$(echo "$end_time - $start_time" | bc)
    local create_rate=$(echo "scale=2; 1000 / $create_time" | bc)
    
    # Test file deletion
    start_time=$(date +%s.%N)
    rm -rf "$test_dir"
    end_time=$(date +%s.%N)
    local delete_time=$(echo "$end_time - $start_time" | bc)
    local delete_rate=$(echo "scale=2; 1000 / $delete_time" | bc)
    
    print_success "File Operations ($test_name): Create ${create_rate} files/s, Delete ${delete_rate} files/s"
    
    echo "$create_rate:$delete_rate"
}

# Function to test application launch time
test_app_launch() {
    local test_path="$1"
    local test_name="$2"
    
    print_status "Testing application launch simulation: $test_name"
    
    # Create a large binary file to simulate app launch
    local app_sim="$test_path/app_simulation_${TEST_SIZE_MB}MB.bin"
    dd if=/dev/zero of="$app_sim" bs=1m count="$TEST_SIZE_MB" 2>/dev/null
    
    # Clear caches
    sudo purge 2>/dev/null || true
    sync
    
    # Simulate app launch by reading the entire file
    local start_time=$(date +%s.%N)
    cat "$app_sim" > /dev/null
    local end_time=$(date +%s.%N)
    
    local launch_time=$(echo "$end_time - $start_time" | bc)
    
    print_success "App Launch Simulation ($test_name): ${launch_time}s"
    
    # Clean up
    rm "$app_sim"
    
    echo "$launch_time"
}

# Function to generate performance report
generate_report() {
    local internal_seq_read="$1"
    local internal_seq_write="$2"
    local internal_random="$3"
    local internal_fileops="$4"
    local internal_launch="$5"
    local external_seq_read="$6"
    local external_seq_write="$7"
    local external_random="$8"
    local external_fileops="$9"
    local external_launch="${10}"
    
    local report=""
    report+="Performance Test Results\n"
    report+="========================\n\n"
    
    report+="Sequential Read Performance:\n"
    report+="  Internal Drive: ${internal_seq_read} MB/s\n"
    report+="  External Drive: ${external_seq_read} MB/s\n"
    report+="  Ratio: $(echo "scale=2; $external_seq_read / $internal_seq_read * 100" | bc)%\n\n"
    
    report+="Sequential Write Performance:\n"
    report+="  Internal Drive: ${internal_seq_write} MB/s\n"
    report+="  External Drive: ${external_seq_write} MB/s\n"
    report+="  Ratio: $(echo "scale=2; $external_seq_write / $internal_seq_write * 100" | bc)%\n\n"
    
    report+="Random I/O Performance:\n"
    report+="  Internal Drive: ${internal_random} ops/s\n"
    report+="  External Drive: ${external_random} ops/s\n"
    report+="  Ratio: $(echo "scale=2; $external_random / $internal_random * 100" | bc)%\n\n"
    
    local int_create=$(echo "$internal_fileops" | cut -d: -f1)
    local int_delete=$(echo "$internal_fileops" | cut -d: -f2)
    local ext_create=$(echo "$external_fileops" | cut -d: -f1)
    local ext_delete=$(echo "$external_fileops" | cut -d: -f2)
    
    report+="File Operations Performance:\n"
    report+="  Internal Drive: Create ${int_create} files/s, Delete ${int_delete} files/s\n"
    report+="  External Drive: Create ${ext_create} files/s, Delete ${ext_delete} files/s\n\n"
    
    report+="Application Launch Simulation:\n"
    report+="  Internal Drive: ${internal_launch}s\n"
    report+="  External Drive: ${external_launch}s\n"
    report+="  Difference: $(echo "scale=2; $external_launch - $internal_launch" | bc)s\n\n"
    
    # Performance assessment
    report+="Performance Assessment:\n"
    report+="======================\n"
    
    local read_ratio=$(echo "scale=0; $external_seq_read / $internal_seq_read * 100" | bc)
    local write_ratio=$(echo "scale=0; $external_seq_write / $internal_seq_write * 100" | bc)
    
    if [[ $read_ratio -gt 80 && $write_ratio -gt 80 ]]; then
        report+="✅ EXCELLENT: External drive performance is very good (>80% of internal)\n"
    elif [[ $read_ratio -gt 60 && $write_ratio -gt 60 ]]; then
        report+="✅ GOOD: External drive performance is acceptable (>60% of internal)\n"
    elif [[ $read_ratio -gt 40 && $write_ratio -gt 40 ]]; then
        report+="⚠️  FAIR: External drive performance is adequate but could be improved\n"
    else
        report+="❌ POOR: External drive performance is significantly slower than internal\n"
    fi
    
    report+="\nRecommendations:\n"
    
    if [[ $read_ratio -lt 50 || $write_ratio -lt 50 ]]; then
        report+="• Consider using USB 3.0+ or Thunderbolt connection\n"
        report+="• Use an SSD instead of HDD for external storage\n"
        report+="• Check cable quality and connection stability\n"
    fi
    
    if [[ $(echo "$external_launch > 3" | bc) -eq 1 ]]; then
        report+="• Keep frequently used applications on internal drive\n"
        report+="• Consider using Fusion Drive for better app performance\n"
    fi
    
    report+="• Disable Spotlight indexing on external drive for better performance\n"
    report+="• Keep external drive defragmented and maintain 20%+ free space\n"
    report+="• Use APFS format for better performance with small files\n"
    
    echo -e "$report"
    echo -e "$report" >> "$OUTPUT_FILE"
}

# Main function
main() {
    local quick_mode=false
    local verbose=false
    
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -s|--size)
                TEST_SIZE_MB="$2"
                shift 2
                ;;
            -i|--internal)
                TEST_DIR_INTERNAL="$2"
                shift 2
                ;;
            -e|--external)
                TEST_DIR_EXTERNAL="$2"
                shift 2
                ;;
            -o|--output)
                OUTPUT_FILE="$2"
                shift 2
                ;;
            -q|--quick)
                quick_mode=true
                TEST_SIZE_MB=256
                shift
                ;;
            -v|--verbose)
                verbose=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                print_error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
    
    echo "Mac Mini External Storage - Performance Test"
    echo "============================================="
    
    if [[ $quick_mode == true ]]; then
        print_status "Running in quick mode (${TEST_SIZE_MB}MB test files)"
    fi
    
    # Check if bc is available
    if ! command -v bc &> /dev/null; then
        print_error "bc calculator not found. Please install: brew install bc"
        exit 1
    fi
    
    check_prerequisites
    get_system_info
    
    print_status "Starting performance tests..."
    print_status "This may take several minutes..."
    
    # Test internal drive
    print_status "Testing internal drive performance..."
    local internal_seq_read=$(test_sequential_read "$TEST_DIR_INTERNAL" "Internal")
    local internal_seq_write=$(test_sequential_write "$TEST_DIR_INTERNAL" "Internal")
    local internal_random=$(test_random_io "$TEST_DIR_INTERNAL" "Internal")
    local internal_fileops=$(test_file_operations "$TEST_DIR_INTERNAL" "Internal")
    local internal_launch=$(test_app_launch "$TEST_DIR_INTERNAL" "Internal")
    
    # Test external drive
    print_status "Testing external drive performance..."
    local external_seq_read=$(test_sequential_read "$TEST_DIR_EXTERNAL" "External")
    local external_seq_write=$(test_sequential_write "$TEST_DIR_EXTERNAL" "External")
    local external_random=$(test_random_io "$TEST_DIR_EXTERNAL" "External")
    local external_fileops=$(test_file_operations "$TEST_DIR_EXTERNAL" "External")
    local external_launch=$(test_app_launch "$TEST_DIR_EXTERNAL" "External")
    
    # Generate comprehensive report
    generate_report "$internal_seq_read" "$internal_seq_write" "$internal_random" \
                   "$internal_fileops" "$internal_launch" \
                   "$external_seq_read" "$external_seq_write" "$external_random" \
                   "$external_fileops" "$external_launch"
    
    print_success "Performance test completed!"
    print_status "Detailed results saved to: $OUTPUT_FILE"
}

main "$@"