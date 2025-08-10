# Installation Guide

This guide provides step-by-step instructions for implementing each storage integration method on your Mac mini.

## 🚨 Pre-Installation Requirements

### Essential Preparations
1. **Complete System Backup**
   ```bash
   # Use Time Machine or create disk image backup
   sudo tmutil startbackup
   ```

2. **Check System Compatibility**
   ```bash
   # Verify macOS version (10.14+ required for APFS Fusion)
   sw_vers
   
   # Check available storage
   df -h
   
   # List all drives
   diskutil list
   ```

3. **External Drive Requirements**
   - USB 3.0+ or Thunderbolt connection
   - Minimum 500GB recommended
   - High-quality cable (avoid cheap adapters)

## Method 1: Symbolic Links (Recommended)

### Step 1: Prepare External Drive

1. **Connect and identify your external drive**
   ```bash
   diskutil list
   # Note your external drive identifier (e.g., disk2)
   ```

2. **Format the external drive**
   ```bash
   # Replace disk2 with your drive identifier
   sudo diskutil eraseDisk APFS "MacStorage" GPT disk2
   ```

3. **Create directory structure**
   ```bash
   mkdir -p /Volumes/MacStorage/UserData/{Documents,Desktop,Pictures,Movies,Music}
   mkdir -p /Volumes/MacStorage/AppData/{Libraries,Caches}
   ```

### Step 2: Move and Link Core Directories

1. **Move Documents folder**
   ```bash
   # Backup current Documents
   cp -R ~/Documents ~/Documents_backup
   
   # Move Documents to external drive
   mv ~/Documents /Volumes/MacStorage/UserData/
   
   # Create symbolic link
   ln -s /Volumes/MacStorage/UserData/Documents ~/Documents
   ```

2. **Move Desktop folder**
   ```bash
   # Move Desktop contents
   mv ~/Desktop /Volumes/MacStorage/UserData/
   
   # Create symbolic link
   ln -s /Volumes/MacStorage/UserData/Desktop ~/Desktop
   ```

3. **Move Pictures folder**
   ```bash
   # Move Pictures (including Photos library)
   mv ~/Pictures /Volumes/MacStorage/UserData/
   
   # Create symbolic link
   ln -s /Volumes/MacStorage/UserData/Pictures ~/Pictures
   ```

### Step 3: Configure Auto-Mount

1. **Open System Settings**
   - Go to System Settings > General > Login Items

2. **Add external drive to Login Items**
   - Click the "+" button
   - Navigate to your external drive under "Volumes"
   - Select your drive and click "Add"
   - Optional: Check "Hide" to prevent Finder window from opening

### Step 4: Test and Verify

1. **Test symbolic links**
   ```bash
   # Verify links are working
   ls -la ~/Documents
   ls -la ~/Desktop
   ls -la ~/Pictures
   ```

2. **Test applications**
   - Open Finder and navigate to Documents
   - Test file creation and editing
   - Verify Photos app can access Pictures library

3. **Test auto-mount**
   - Restart your Mac mini
   - Verify external drive mounts automatically
   - Check that all symbolic links are functional

## Method 2: APFS Fusion Drive (Advanced)

### ⚠️ Critical Warning
This method combines drives into a single volume. **Data loss is possible if the process fails.** Ensure you have complete backups of both drives.

### Step 1: Preparation

1. **Backup both internal and external drives completely**
2. **Boot from macOS Recovery** (hold Cmd+R during startup)
3. **Open Terminal from Utilities menu**

### Step 2: Create Fusion Drive

1. **Identify drive identifiers**
   ```bash
   diskutil list
   # Note internal drive (usually disk0) and external drive identifiers
   ```

2. **Create APFS Fusion container**
   ```bash
   # Replace disk0s2 with internal drive and disk1 with external drive
   diskutil apfs createContainer -main disk0s2 -secondary disk1
   ```

3. **Create volume in Fusion container**
   ```bash
   diskutil apfs addVolume /dev/diskX APFS "Macintosh HD" -role System
   ```

### Step 3: Install macOS

1. **Download and install macOS** to the new Fusion volume
2. **Restore data** from your backup
3. **Verify Fusion drive is working**
   ```bash
   diskutil apfs list
   ```

## Method 3: APFS Container Integration

### Step 1: Format External Drive

1. **Open Disk Utility**
2. **Select external drive** (not partition)
3. **Click Erase**
   - Name: MacStorage
   - Format: APFS
   - Scheme: GUID Partition Map

### Step 2: Create Volume Structure

1. **In Disk Utility, select the APFS container**
2. **Click the "+" button to add volumes**
3. **Create organized volumes**:
   - UserData (for Documents, Desktop, etc.)
   - AppData (for application libraries)
   - Archive (for old files)
   - Projects (for active work)

### Step 3: Selective Integration

1. **Move specific folders to appropriate volumes**
   ```bash
   # Move large application libraries
   mv ~/Library/Application\ Support/Adobe /Volumes/MacStorage/AppData/
   ln -s /Volumes/MacStorage/AppData/Adobe ~/Library/Application\ Support/Adobe
   
   # Move project directories
   mv ~/Developer /Volumes/MacStorage/Projects/
   ln -s /Volumes/MacStorage/Projects/Developer ~/Developer
   ```

2. **Configure volume auto-mounting**
   - Add each volume to Login Items individually
   - Test mounting after restart

## Post-Installation Optimization

### Performance Monitoring

1. **Check read/write speeds**
   ```bash
   # Test write speed
   dd if=/dev/zero of=~/Desktop/testfile bs=1024k count=1024
   
   # Test read speed  
   dd if=~/Desktop/testfile of=/dev/null bs=1024k count=1024
   
   # Clean up
   rm ~/Desktop/testfile
   ```

2. **Monitor system performance**
   - Use Activity Monitor to watch disk usage
   - Check for any unusual CPU usage
   - Monitor available storage space

### Security Considerations

1. **Set appropriate permissions**
   ```bash
   # Ensure proper ownership
   sudo chown -R $(whoami):staff /Volumes/MacStorage/UserData
   
   # Set secure permissions
   chmod -R 755 /Volumes/MacStorage/UserData
   ```

2. **Enable FileVault** (if not already enabled)
   - System Settings > Privacy & Security > FileVault

## Troubleshooting Quick Fixes

### Symbolic Link Issues
```bash
# Fix broken symbolic links
unlink ~/Documents
ln -s /Volumes/MacStorage/UserData/Documents ~/Documents
```

### Mount Issues
```bash
# Manual mount external drive
diskutil mount /dev/diskX

# Check mount status
mount | grep MacStorage
```

### Permission Issues
```bash
# Fix ownership issues
sudo chown -R $(whoami):staff /Volumes/MacStorage/
```

## Rollback Procedures

### Reverting Symbolic Links
```bash
# Remove symbolic link
unlink ~/Documents

# Restore original folder
mv /Volumes/MacStorage/UserData/Documents ~/Documents
```

### Complete Rollback
1. Copy all data back to internal drive
2. Remove symbolic links
3. Remove external drive from Login Items
4. Format external drive (optional)

---

For troubleshooting specific issues, see [TROUBLESHOOTING.md](TROUBLESHOOTING.md)