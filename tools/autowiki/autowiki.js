import { promises as fs } from 'node:fs';
import path from 'node:path';

const { USERNAME, PASSWORD } = process.env;
const API_URL = 'https://bs.ss220.club/api.php';

if (!USERNAME) {
  console.error('USERNAME was not set.');
  process.exit(1);
}

if (!PASSWORD) {
  console.error('PASSWORD was not set.');
  process.exit(1);
}

const PAGE_EDIT_FILENAME = process.argv[2];

if (!PAGE_EDIT_FILENAME) {
  console.error('No filename specified to edit pages');
  process.exit(1);
}

const FILE_EDIT_FILENAME = process.argv[3];

if (!FILE_EDIT_FILENAME) {
  console.error('No filename specified to edit files');
  process.exit(1);
}

const MAX_RATE_LIMIT_RETRIES = 5;
const RATE_LIMIT_RETRY_DELAY = 5000;

const sleep = (delay) => new Promise((resolve) => setTimeout(resolve, delay));

function createApiError(code, message) {
  const error = new Error(message || code);
  error.code = code;
  return error;
}

class MediaWikiClient {
  constructor(apiUrl) {
    this.apiUrl = apiUrl;
    this.cookies = new Map();
    this.editToken = null;
  }

  storeCookies(response) {
    const setCookies = response.headers.getSetCookie?.() ?? [];
    for (const raw of setCookies) {
      const pair = raw.split(';', 1)[0];
      const separator = pair.indexOf('=');
      if (separator <= 0) {
        continue;
      }
      const name = pair.slice(0, separator).trim();
      const value = pair.slice(separator + 1).trim();
      if (!value) {
        this.cookies.delete(name);
      } else {
        this.cookies.set(name, value);
      }
    }
  }

  cookieHeader() {
    if (this.cookies.size === 0) {
      return undefined;
    }
    return Array.from(this.cookies.entries())
      .map(([name, value]) => `${name}=${value}`)
      .join('; ');
  }

  async request(method, bodyOrParams) {
    const headers = { 'User-Agent': 'BandaStation-Autowiki/1.0' };
    const cookie = this.cookieHeader();
    if (cookie) {
      headers.Cookie = cookie;
    }

    let url = this.apiUrl;
    const options = { method, headers, redirect: 'error' };
    if (method === 'GET') {
      const query = new URLSearchParams(bodyOrParams);
      url = `${this.apiUrl}?${query.toString()}`;
    } else if (bodyOrParams instanceof FormData) {
      options.body = bodyOrParams;
    } else {
      headers['Content-Type'] = 'application/x-www-form-urlencoded';
      options.body = new URLSearchParams(bodyOrParams).toString();
    }

    const response = await fetch(url, options);
    this.storeCookies(response);
    if (!response.ok) {
      throw createApiError(
        `http-${response.status}`,
        `MediaWiki API returned HTTP ${response.status}`,
      );
    }

    const data = await response.json();
    if (data.error) {
      throw createApiError(data.error.code, data.error.info);
    }
    return data;
  }

  async loginGetEditToken({ username, password }) {
    this.editToken = null;
    this.cookies.clear();

    const loginTokenData = await this.request('GET', {
      action: 'query',
      meta: 'tokens',
      type: 'login',
      format: 'json',
    });
    const loginToken = loginTokenData?.query?.tokens?.logintoken;
    if (!loginToken) {
      throw createApiError('missing-login-token', 'Missing login token');
    }

    const loginData = await this.request('POST', {
      action: 'login',
      lgname: username,
      lgpassword: password,
      lgtoken: loginToken,
      format: 'json',
    });
    if (loginData?.login?.result !== 'Success') {
      throw createApiError(
        loginData?.login?.result || 'login-failed',
        loginData?.login?.reason || 'MediaWiki login failed',
      );
    }

    const csrfData = await this.request('GET', {
      action: 'query',
      meta: 'tokens',
      type: 'csrf',
      format: 'json',
    });
    const csrfToken = csrfData?.query?.tokens?.csrftoken;
    if (!csrfToken || csrfToken === '+\\') {
      throw createApiError('missing-csrf-token', 'Missing CSRF token');
    }
    this.editToken = csrfToken;
  }

  async edit(title, text, summary) {
    return this.request('POST', {
      action: 'edit',
      title,
      text,
      summary,
      token: this.editToken,
      bot: '1',
      format: 'json',
    });
  }

  async upload(filename, filePath, comment) {
    const content = await fs.readFile(filePath);
    const form = new FormData();
    form.set('action', 'upload');
    form.set('filename', filename);
    form.set('comment', comment);
    form.set('ignorewarnings', '1');
    form.set('token', this.editToken);
    form.set('format', 'json');
    form.set('file', new Blob([content]), path.basename(filePath));
    return this.request('POST', form);
  }
}

async function withRateLimitRetry(operation, description, refreshToken) {
  let tokenRefreshes = 0;

  for (let attempt = 0; ; attempt++) {
    try {
      return await operation();
    } catch (error) {
      if (error.code === 'badtoken' && refreshToken && tokenRefreshes === 0) {
        tokenRefreshes++;
        console.log(
          `${description} received an invalid token; logging in again`,
        );
        await withRateLimitRetry(refreshToken, 'Refreshing login');
        continue;
      }

      if (error.code !== 'ratelimited' || attempt >= MAX_RATE_LIMIT_RETRIES) {
        throw error;
      }

      const delay = RATE_LIMIT_RETRY_DELAY * 2 ** attempt;
      console.log(
        `${description} was rate limited; retrying in ${delay / 1000}s ` +
          `(${attempt + 1}/${MAX_RATE_LIMIT_RETRIES})`,
      );
      await sleep(delay);
    }
  }
}

async function main() {
  console.log(`Reading from ${PAGE_EDIT_FILENAME}`);
  const editFile = (await fs.readFile(PAGE_EDIT_FILENAME, 'utf8')).split('\n');

  console.log(`Logging in as ${USERNAME}`);

  const bot = new MediaWikiClient(API_URL);
  const login = () =>
    bot.loginGetEditToken({
      username: USERNAME,
      password: PASSWORD,
    });

  await withRateLimitRetry(login, 'Logging in');

  console.log('Logged in');

  // This is not Promise.all as to not flood with a bunch of traffic at once
  for (const editLine of editFile) {
    if (editLine.length === 0) {
      continue;
    }

    let { title, text } = JSON.parse(editLine);
    text =
      '<noinclude><b>This page is automated by Autowiki. Do NOT edit it manually.</b></noinclude>' +
      text;

    console.log(`Editing ${title}...`);
    await withRateLimitRetry(
      () =>
        bot.edit(title, text, `Autowiki edit @ ${new Date().toISOString()}`),
      `Editing ${title}`,
      login,
    );
  }

  // Same here
  for (const asset of await fs.readdir(FILE_EDIT_FILENAME)) {
    const assetPath = `${FILE_EDIT_FILENAME}/${asset}`;
    const assetName = `Autowiki-${asset}`;

    console.log(`Replacing ${assetName}...`);
    await withRateLimitRetry(
      () =>
        bot.upload(
          assetName,
          assetPath,
          `Autowiki upload @ ${new Date().toISOString()}`,
        ),
      `Replacing ${assetName}`,
      login,
    ).catch((error) => {
      if (error.code === 'fileexists-no-change') {
        console.log(`${assetName} is an exact duplicate`);
      } else {
        return Promise.reject(error);
      }
    });
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
