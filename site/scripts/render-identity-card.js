const { mkdirSync, readFileSync, writeFileSync } = require('node:fs');
const path = require('node:path');
const nunjucks = require('nunjucks');
const sass = require('sass');
const loadIdentity = require('../src/data/identity');

const site = path.resolve(__dirname, '..');
const templateDir = path.join(site, 'identity-card');
const outputDir = path.join(site, '.build/identity-card');
const outputFile = path.join(outputDir, 'index.html');

const { author, cardSections } = loadIdentity();
const { css } = sass.compile(path.join(templateDir, 'card.scss'));
const logo = readFileSync(path.join(site, 'src/assets/android-chrome-256x256.png'));

const templates = nunjucks.configure(templateDir, { autoescape: true, throwOnUndefined: true });
const html = templates.render('index.njk', {
    author,
    cardSections,
    css,
    logo: `data:image/png;base64,${logo.toString('base64')}`,
});

mkdirSync(outputDir, { recursive: true });
writeFileSync(outputFile, html);
console.log(`Wrote ${path.relative(site, outputFile)} (${Buffer.byteLength(html)} bytes).`);
