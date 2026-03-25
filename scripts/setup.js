const fs = require('fs');
const path = require('path');
const https = require('https');
const { execSync } = require('child_process');
const tar = require('tar');

// Configuration
const IOTA_VERSION = 'v1.17.1-rc';
const BIN_DIR = path.join(__dirname, '..', 'bin');
const IOTA_BIN = path.join(BIN_DIR, 'iota');
const IOTA_CONFIG_DIR = path.join(__dirname, '..', '.iota');

// Determine platform and architecture
const platform = process.platform;
const arch = process.arch;

let artifactName = '';

if (platform === 'darwin') {
    if (arch === 'arm64') {
        artifactName = `iota-${IOTA_VERSION}-macos-arm64.tgz`;
    } else {
        artifactName = `iota-${IOTA_VERSION}-macos-x86_64.tgz`;
    }
} else if (platform === 'linux') {
    if (arch === 'x64') {
        artifactName = `iota-${IOTA_VERSION}-ubuntu-x86_64.tgz`;
    } else {
        console.error('Unsupported Linux architecture:', arch);
        process.exit(1);
    }
} else {
    console.error('Unsupported platform:', platform);
    process.exit(1);
}

const DOWNLOAD_URL = `https://github.com/iotaledger/iota/releases/download/${IOTA_VERSION}/${artifactName}`;

async function downloadFile(url, dest) {
    return new Promise((resolve, reject) => {
        const file = fs.createWriteStream(dest);
        https.get(url, (response) => {
            if (response.statusCode === 302 || response.statusCode === 301) {
                downloadFile(response.headers.location, dest).then(resolve).catch(reject);
                return;
            }
            if (response.statusCode !== 200) {
                reject(new Error(`Failed to download: ${response.statusCode}`));
                return;
            }
            response.pipe(file);
            file.on('finish', () => {
                file.close();
                resolve();
            });
        }).on('error', (err) => {
            fs.unlink(dest, () => reject(err));
        });
    });
}

async function setup() {
    console.log('--- IOTA Environment Setup ---');

    // 1. Create bin directory
    if (!fs.existsSync(BIN_DIR)) {
        fs.mkdirSync(BIN_DIR, { recursive: true });
    }

    // 2. Download IOTA CLI if not present
    if (!fs.existsSync(IOTA_BIN)) {
        console.log(`Downloading IOTA CLI (${IOTA_VERSION})...`);
        const tarPath = path.join(BIN_DIR, artifactName);
        
        try {
            await downloadFile(DOWNLOAD_URL, tarPath);
            console.log('Extracting...');
            await tar.x({
                file: tarPath,
                cwd: BIN_DIR,
                strip: 0 // Keep structure if needed, but usually binary is at root or inside folder
            });
            
            // Clean up tar file
            fs.unlinkSync(tarPath);
            
            // Ensure binary is executable
            if (fs.existsSync(IOTA_BIN)) {
                fs.chmodSync(IOTA_BIN, '755');
                console.log('IOTA CLI installed successfully.');
            } else {
                // Sometimes extraction puts it in a subfolder
                // For now, assume it extracts correctly or we need to find it
                const files = fs.readdirSync(BIN_DIR);
                const extractedFolder = files.find(f => f.startsWith('iota-') && fs.lstatSync(path.join(BIN_DIR, f)).isDirectory());
                 if (extractedFolder) {
                    const src = path.join(BIN_DIR, extractedFolder, 'iota'); // Adjust if needed
                    if(fs.existsSync(src)){
                        fs.renameSync(src, IOTA_BIN);
                        console.log('Moved binary to bin/iota');
                        fs.chmodSync(IOTA_BIN, '755');
                    }
                }
            }

        } catch (error) {
            console.error('Error downloading/installing IOTA CLI:', error);
            // Fallback: check if user has it locally already? (Handled by check above)
        }
    } else {
        console.log('IOTA CLI already installed.');
    }

    // 3. Setup Configuration
    if (!fs.existsSync(IOTA_CONFIG_DIR)) {
        console.log('Initializing IOTA configuration...');
        fs.mkdirSync(IOTA_CONFIG_DIR, { recursive: true });
        
        // Use iota client command to init if needed, or just create empty structure
        // But for testnet, we can try to run a command that inits it
        try {
            // This might fail if interactive, so we might skip automatic init if it requires input
            // But we can check if we can provide a default config
            // For now, just ensuring the directory exists is a good step.
            console.log(`Config directory created at ${IOTA_CONFIG_DIR}`);
        } catch (e) {
            console.error('Error init config:', e);
        }
    } else {
        console.log('IOTA configuration already exists.');
    }

    // 4. Ensure iota.sh is executable
    const scriptPath = path.join(__dirname, '..', 'iota.sh');
    if (fs.existsSync(scriptPath)) {
        fs.chmodSync(scriptPath, '755');
        console.log('iota.sh is executable.');
    }

    console.log('\nSetup complete! You can now use `npm run iota` to interact with the CLI.');
}

setup();
