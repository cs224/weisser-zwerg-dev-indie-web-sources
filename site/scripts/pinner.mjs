import { spawnSync } from 'node:child_process';
import { accessSync, constants, readFileSync, statSync } from 'node:fs';
import { homedir } from 'node:os';
import { join, resolve } from 'node:path';
import { setTimeout as wait } from 'node:timers/promises';
import { privateKeyFromProtobuf } from '@libp2p/crypto/keys';
import { base32 } from 'multiformats/bases/base32';
import { base36 } from 'multiformats/bases/base36';
import { CID } from 'multiformats/cid';
import { ipnsKeyPaths } from './ipns-key-paths.mjs';

const config = process.env.PINNER_CURL_CONFIG || join(homedir(), '.config/pinner/ipfs.curl');
const ipnsDecoder = base32.decoder.or(base36.decoder);

function run(command, args, input) {
    const result = spawnSync(command, args, { encoding: 'utf8', input });
    if (result.error) throw new Error(`${command} failed: ${result.error.message}`);
    if (result.status !== 0) {
        throw new Error(result.stderr.trim() || `${command} failed (${result.signal ?? result.status})`);
    }
    return result.stdout;
}

function request(path, { json, form, time = 30 } = {}) {
    const args = [
        '--disable', '--config', config, '--silent', '--show-error', '--no-verbose',
        '--fail-with-body', '--connect-timeout', '10', '--max-time', String(time),
        '--write-out', '\n%{http_code}',
    ];
    if (json !== undefined) args.push('--json', '@-');
    if (form) args.push('--form', form);

    const response = run('curl', [...args, `https://ipfs.pinner.xyz${path}`], JSON.stringify(json));
    const separator = response.lastIndexOf('\n');
    const status = Number(response.slice(separator + 1));
    if (status < 200 || status >= 300 || !Number.isInteger(status)) {
        throw new Error(`Pinner ${path} returned an unexpected HTTP status`);
    }
    try {
        return JSON.parse(response.slice(0, separator));
    } catch {
        throw new Error(`Pinner ${path} returned invalid JSON`);
    }
}

function publicName(value) {
    const cid = CID.parse(value, ipnsDecoder);
    if (cid.code !== 0x72) throw new Error('Expected a libp2p IPNS name');
    return cid.toString(base36);
}

function findKey(name) {
    let start = 0;
    for (;;) {
        const { data, total } = request(`/api/ipns/keys?_start=${start}&_end=${start + 50}`);
        if (!Array.isArray(data) || !Number.isSafeInteger(total)) {
            throw new Error('Pinner returned an invalid IPNS key list');
        }
        const key = data.find(item => publicName(item.ipns_name) === name);
        if (key) return key;
        start += data.length;
        if (!data.length || start >= total) return undefined;
    }
}

function keyId(key) {
    if (!Number.isSafeInteger(key.id) || key.id < 1) throw new Error('Pinner returned an invalid key ID');
    return key.id;
}

function importKey(label) {
    const { privatePath, publicPath } = ipnsKeyPaths(label);
    const name = publicName(readFileSync(publicPath, 'utf8').trim());
    const existing = findKey(name);
    if (existing) {
        console.log(`${name} already imported as Pinner key ${keyId(existing)}`);
        return;
    }

    const keyBytes = readFileSync(privatePath);
    if (privateKeyFromProtobuf(keyBytes).publicKey.toCID().toString(base36) !== name) {
        throw new Error(`The signing key does not match the public name in ${publicPath}`);
    }
    const imported = request('/api/ipns/keys', { json: { name: label, key: keyBytes.toString('base64') } });
    if (publicName(imported.ipns_name) !== name) throw new Error('Pinner returned a different IPNS name');
    console.log(`${name} imported as Pinner key ${keyId(imported)}`);
}

function contentCID(value) {
    return CID.parse(value).toV1().toString();
}

function pinStatuses(root) {
    const query = new URLSearchParams({ cid: root, status: 'queued,pinning,pinned,failed', limit: '100' });
    const { results } = request(`/pins?${query}`);
    if (!Array.isArray(results)) throw new Error('Pinner returned an invalid pin list');
    return results.filter(item => contentCID(item.pin.cid) === root).map(item => item.status);
}

async function uploadCar(file) {
    const path = resolve(file);
    if (!statSync(path).isFile()) throw new Error(`Expected a CAR file at ${path}`);
    const roots = run('ipfs-car', ['roots', path]).trim().split(/\s+/);
    if (!roots[0] || roots.length !== 1) throw new Error('Expected exactly one root CID in the CAR');
    const root = contentCID(roots[0]);
    let statuses = pinStatuses(root);
    if (!statuses.some(status => ['queued', 'pinning', 'pinned'].includes(status))) {
        console.error(`Uploading ${path} to Pinner`);
        const quotedPath = path.replaceAll('\\', '\\\\').replaceAll('"', '\\"');
        const uploaded = request('/api/upload', {
            form: `file=@"${quotedPath}";type=application/vnd.ipld.car`,
            time: 300,
        });
        if (contentCID(uploaded.CID) !== root) throw new Error('Pinner returned a different CAR root CID');
    }

    const deadline = Date.now() + 120_000;
    if (!statuses.includes('pinned')) console.error(`Waiting for Pinner to pin ${root}`);
    while (!statuses.includes('pinned') && Date.now() < deadline) {
        await wait(2_000);
        statuses = pinStatuses(root);
    }
    if (!statuses.includes('pinned')) {
        throw new Error(`Pinner did not confirm pinning ${root} (last status: ${statuses.join(', ') || 'none'})`);
    }
    console.log(roots[0]);
}

function updateIpns(label, target) {
    const cid = contentCID(target);
    const { publicPath } = ipnsKeyPaths(label);
    const name = publicName(readFileSync(publicPath, 'utf8').trim());
    const key = findKey(name);
    if (!key) throw new Error(`Import ${name} first with npm run pinner:ipns:import -- ${label}`);

    const published = request('/api/ipns/publish', { json: { key_id: keyId(key), cid }, time: 120 });
    if (published.name !== key.peer_id && publicName(published.name) !== name) {
        throw new Error('Pinner reported publishing a different IPNS name');
    }
    if (contentCID(published.value.replace(/^\/ipfs\//, '')) !== cid) {
        throw new Error('Pinner reported publishing a different CID');
    }
    console.log(`${name} → /ipfs/${cid}`);
}

const commands = {
    'ipns:import': { run: importKey, args: ['LABEL'] },
    'car:upload': { run: uploadCar, args: ['CAR_FILE'] },
    'ipns:update': { run: updateIpns, args: ['LABEL', 'CID'] },
};

try {
    const [operation, ...args] = process.argv.slice(2);
    if (!Object.hasOwn(commands, operation)) throw new Error('Expected a Pinner operation');
    const command = commands[operation];
    if (args.length !== command.args.length) {
        throw new Error(`Usage: npm run pinner:${operation} -- ${command.args.join(' ')}`);
    }
    accessSync(config, constants.R_OK);
    await command.run(...args);
} catch (error) {
    console.error(error.message);
    process.exitCode = 1;
}
