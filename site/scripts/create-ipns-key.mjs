import { linkSync, mkdirSync, mkdtempSync, rmSync, unlinkSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { generateKeyPair, privateKeyToProtobuf } from '@libp2p/crypto/keys';
import { base36 } from 'multiformats/bases/base36';
import { ipnsKeyPaths } from './ipns-key-paths.mjs';

async function createKey(args) {
    const [label] = args;
    if (args.length !== 1) {
        throw new Error('Usage: npm run ipns:create -- LABEL (letters, digits, hyphens, underscores)');
    }

    const { directory, privatePath, publicPath } = ipnsKeyPaths(label);

    const key = await generateKeyPair('Ed25519');
    const publicName = key.publicKey.toCID().toString(base36);
    mkdirSync(directory, { recursive: true, mode: 0o700 });
    const staging = mkdtempSync(join(directory, '.create-'));

    try {
        const stagedPrivate = join(staging, 'private');
        const stagedPublic = join(staging, 'public');
        writeFileSync(stagedPrivate, privateKeyToProtobuf(key), { mode: 0o600 });
        writeFileSync(stagedPublic, `${publicName}\n`, { mode: 0o600 });

        // Install both files without replacing existing keys or public names.
        linkSync(stagedPrivate, privatePath);
        try {
            linkSync(stagedPublic, publicPath);
        } catch (error) {
            unlinkSync(privatePath);
            throw error;
        }
    } finally {
        rmSync(staging, { recursive: true, force: true });
    }

    console.log(publicName);
    console.log(`Saved ${privatePath} and ${publicPath}`);
}

try {
    await createKey(process.argv.slice(2));
} catch (error) {
    if (error.code === 'EEXIST') {
        console.error(`IPNS file already exists at ${error.dest ?? error.path}`);
    } else {
        console.error(error.message);
    }
    process.exitCode = 1;
}
