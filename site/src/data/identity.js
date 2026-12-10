const { readFileSync } = require('node:fs');
const path = require('node:path');
const yaml = require('js-yaml');

const identityFile = path.resolve(__dirname, '../../identity.yaml');

module.exports = function () {
    const identity = yaml.load(readFileSync(identityFile, 'utf8'), { filename: identityFile });
    if (identity.schema_version !== 2) {
        throw new Error(`Expected schema_version 2 in ${identityFile}`);
    }

    function getReference(key) {
        if (!Object.hasOwn(identity.references, key)) {
            throw new Error(`Unknown reference "${key}" in ${identityFile}`);
        }
        const { label, value, links = [] } = identity.references[key];
        if (!value && !links.length) {
            throw new Error(`Reference "${key}" needs a value or a link in ${identityFile}`);
        }
        for (const { url } of links) {
            if (!URL.canParse(url) || !['https:', 'http:', 'mailto:'].includes(new URL(url).protocol)) {
                throw new Error(`Invalid link "${url}" for reference "${key}" in ${identityFile}`);
            }
        }
        return { key, label: label ?? value ?? links[0].label ?? links[0].url, value, links };
    }

    const homepageLinks = identity.homepage.identities.map(({ ref, label, rel = [] }) => {
        const reference = getReference(ref);
        if (!reference.links.length) {
            throw new Error(`Homepage reference "${ref}" needs a link in ${identityFile}`);
        }
        return { href: reference.links[0].url, label: label ?? reference.label, rel: rel.join(' ') };
    });

    const cardSections = identity.identity_card.sections.map(({ title, references }) => ({
        title,
        references: references.map(getReference),
    }));

    return { ...identity, homepageLinks, cardSections };
};
