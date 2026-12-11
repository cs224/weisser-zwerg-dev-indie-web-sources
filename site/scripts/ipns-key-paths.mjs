import { homedir } from 'node:os';
import { isAbsolute, join } from 'node:path';

export function ipnsKeyPaths(label) {
    if (!/^[a-zA-Z0-9][a-zA-Z0-9_-]*$/.test(label)) {
        throw new Error('Use letters, digits, hyphens, and underscores for the IPNS key label. Start with a letter or digit.');
    }

    const xdgConfig = process.env.XDG_CONFIG_HOME;
    const configDir = xdgConfig && isAbsolute(xdgConfig) ? xdgConfig : join(homedir(), '.config');
    const directory = join(configDir, 'ipns');
    return {
        directory,
        privatePath: join(directory, `${label}.key`),
        publicPath: join(directory, `${label}.pub`),
    };
}
