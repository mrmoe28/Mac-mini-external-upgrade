# Troubleshooting Guide

This guide addresses common issues and provides solutions for Mac mini external storage integration problems.

## 🚨 Common Issues and Solutions

### External Drive Won't Mount

**Symptoms**: Drive not appearing in Finder or /Volumes

**Diagnosis**:
```bash
# Check if drive is detected
system_profiler SPUSBDataType | grep -A 10 "Mass Storage"

# List all disks (including unmounted)
diskutil list

# Check mount status
mount | grep -i [drive-name]
```

**Solutions**:

1. **Manual Mount**
   ```bash
   # Find disk identifier
   diskutil list
   
   # Mount specific partition
   sudo diskutil mount /dev/disk2s1
   ```

2. **Fix Corrupted APFS**
   ```bash
   # First aid on the container
   sudo diskutil verifyDisk disk2
   
   # Repair if needed
   sudo diskutil repairDisk disk2
   ```

3. **Reset USB/Thunderbolt**
   ```bash
   # Reset USB subsystem
   sudo kextunload -b com.apple.driver.usb.AppleUSBXHCI
   sudo kextload -b com.apple.driver.usb.AppleUSBXHCI
   ```

### Symbolic Links Broken After Restart

**Symptoms**: Applications can't find files, "File not found" errors

**Diagnosis**:
```bash
# Check symbolic link status
ls -la ~/Documents
ls -la ~/Desktop
ls -la ~/Pictures

# Verify target exists
ls -la /Volumes/MacStorage/UserData/
```

**Solutions**:

1. **Recreate Broken Links**
   ```bash
   # Remove broken link
   unlink ~/Documents
   
   # Recreate proper link
   ln -s /Volumes/MacStorage/UserData/Documents ~/Documents
   ```

2. **Fix Auto-Mount Order**
   - System Settings > General > Login Items
   - Ensure external drive is mounted before applications launch
   - Consider using launch delay script

3. **Create Mount Verification Script**
   ```bash
   #!/bin/bash
   # Save as ~/Scripts/verify-mounts.sh
   
   if [ ! -d "/Volumes/MacStorage" ]; then
       echo "External drive not mounted, attempting mount..."
       diskutil mount /dev/disk2s1
       sleep 2
   fi
   
   # Verify symbolic links
   if [ ! -L ~/Documents ]; then
       ln -s /Volumes/MacStorage/UserData/Documents ~/Documents
   fi
   ```

### Slow Performance Issues

**Symptoms**: Sluggish file operations, long app launch times

**Diagnosis**:
```bash
# Check disk usage and speed
iostat -d 1 5

# Monitor disk activity
sudo fs_usage -w | grep -E "(disk|CACHE)"

# Test read/write speeds
dd if=/dev/zero of=/Volumes/MacStorage/speedtest bs=1m count=100
dd if=/Volumes/MacStorage/speedtest of=/dev/null bs=1m count=100
rm /Volumes/MacStorage/speedtest
```

**Solutions**:

1. **Check Connection Quality**
   - Use high-quality USB 3.0+ or Thunderbolt cable
   - Connect directly to Mac mini (avoid hubs)
   - Ensure external drive has adequate power supply

2. **Optimize APFS**
   ```bash
   # Defragment APFS (rarely needed but can help)
   sudo diskutil apfs updatePreboot /
   
   # Clear caches
   sudo purge
   ```

3. **Reduce Filesystem Overhead**
   ```bash
   # Disable Spotlight indexing on external drive
   sudo mdutil -i off /Volumes/MacStorage
   
   # Add to Spotlight privacy (System Settings > Spotlight > Privacy)
   ```

### Application-Specific Issues

#### Photos App Problems

**Issue**: Photos library not accessible or corrupted

**Solution**:
```bash
# Hold Option key while opening Photos app
# Choose "Other Library" and navigate to external drive

# Or repair library
/System/Library/CoreServices/Applications/Photo\ Library\ Migration\ Utility.app/Contents/MacOS/Photo\ Library\ Migration\ Utility
```

#### Final Cut Pro Issues

**Issue**: Libraries won't open from external drive

**Solution**:
- Ensure external drive is formatted as APFS (not ExFAT)
- Give Final Cut Pro full disk access in Privacy settings
- Move proxy media to internal drive for better performance

#### Xcode/Development Issues

**Issue**: Build failures or missing dependencies

**Solution**:
```bash
# Clear derived data
rm -rf ~/Library/Developer/Xcode/DerivedData

# Reset Xcode caches
sudo xcode-select --reset

# Ensure symlinks point to correct locations
ls -la ~/Library/Developer/
```

### APFS Fusion Drive Issues

#### Fusion Drive Split/Corrupted

**Diagnosis**:
```bash
# Check fusion status
diskutil apfs list | grep -A 5 -B 5 "Fusion"

# Verify container integrity
diskutil verifyContainer disk1
```

**Emergency Recovery**:
```bash
# Boot from Recovery Mode (Cmd+R)
# In Terminal:

# Split fusion drive if corrupted
diskutil apfs deleteContainer disk1

# Recreate if both drives are intact
diskutil apfs createContainer -main disk0s2 -secondary disk2
```

#### Performance Degradation

**Symptoms**: Slower than expected speeds, frequent disk activity

**Solutions**:
1. **Check Available Space** (Fusion needs 20%+ free space)
   ```bash
   df -h /
   ```

2. **Monitor Thermal Throttling**
   - Use fan control software
   - Ensure adequate ventilation
   - Consider external drive cooling

### Auto-Mount Configuration Issues

#### Drive Doesn't Mount at Login

**macOS Sonoma/Ventura**:
1. System Settings > General > Login Items
2. Click "+" button
3. Select volume (not disk) under Network section
4. Ensure "Hide" is unchecked for debugging

#### Multiple Volume Mount Issues

**Solution**:
```bash
# Create launch agent for reliable mounting
# Save as ~/Library/LaunchAgents/com.user.mountexternal.plist

<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.user.mountexternal</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/sbin/diskutil</string>
        <string>mount</string>
        <string>/dev/disk2s1</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
```

### Permission and Security Issues

#### "Operation not permitted" Errors

**Solution**:
1. **Grant Full Disk Access**
   - System Settings > Privacy & Security > Full Disk Access
   - Add Terminal and any affected applications

2. **Fix Ownership**
   ```bash
   # Take ownership of external drive
   sudo chown -R $(whoami):staff /Volumes/MacStorage/
   
   # Set appropriate permissions
   chmod -R 755 /Volumes/MacStorage/UserData/
   ```

#### FileVault Issues with External Drives

**Problem**: Encrypted external drives won't auto-mount

**Solution**:
- Disable FileVault on external drive for auto-mounting
- Or use Disk Utility to manually unlock at startup
- Consider third-party encryption tools for better compatibility

## 🔧 Diagnostic Tools and Commands

### System Information Commands
```bash
# Check system load and disk usage
top -o cpu

# Monitor disk I/O
sudo iotop -d 1

# Check thermal status
sudo powermetrics --samplers smc -n 1 | grep -i temp

# View system logs for disk errors
log stream --predicate 'category contains "disk"' --level debug
```

### Drive Health Monitoring
```bash
# Check SMART status (if supported)
diskutil info disk2 | grep -i smart

# Monitor drive temperature and health
smartctl -a /dev/disk2
```

### Network Drive Troubleshooting
```bash
# For SMB/AFP network drives
smbutil statshares -a

# Test network connectivity
ping -c 4 [server-ip]

# Check mounted network volumes
mount | grep -i smb
```

## 🆘 Emergency Recovery Procedures

### Complete System Recovery

If your system becomes unbootable due to storage configuration:

1. **Boot from Recovery Mode** (Cmd+R)
2. **Disable problematic configurations**
   ```bash
   # Remove symlinks from Recovery Terminal
   rm /Volumes/Macintosh\ HD/Users/[username]/Desktop
   rm /Volumes/Macintosh\ HD/Users/[username]/Documents
   rm /Volumes/Macintosh\ HD/Users/[username]/Pictures
   
   # Recreate original directories
   mkdir /Volumes/Macintosh\ HD/Users/[username]/Desktop
   mkdir /Volumes/Macintosh\ HD/Users/[username]/Documents
   mkdir /Volumes/Macintosh\ HD/Users/[username]/Pictures
   ```

3. **Restore from Time Machine** if needed

### Data Recovery

If external drive fails but data is accessible:

```bash
# Copy critical data back to internal drive
cp -R /Volumes/FailingDrive/UserData/ ~/RecoveredData/

# Use disk recovery tools
diskutil repairVolume /Volumes/FailingDrive
```

## 📞 Getting Help

### Before Asking for Help

1. **Gather system information**:
   ```bash
   system_profiler SPSoftwareDataType > ~/Desktop/system_info.txt
   diskutil list > ~/Desktop/disk_info.txt
   mount > ~/Desktop/mount_info.txt
   ```

2. **Check system logs** for relevant errors
3. **Document exact error messages**
4. **List steps that reproduce the problem**

### Community Resources

- Apple Support Communities
- Reddit r/MacMini and r/Mac
- Stack Exchange Ask Different
- Mac Forums and discussion boards

### Professional Help

Consider professional data recovery services if:
- External drive makes unusual noises
- Data is critical and cannot be restored from backup
- Multiple recovery attempts have failed

---

**Remember**: Always maintain current backups. Most issues can be resolved without data loss if proper backups exist.