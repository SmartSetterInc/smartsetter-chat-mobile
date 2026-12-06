// Copyright (c) 2015-present Mattermost, Inc. All Rights Reserved.
// See LICENSE.txt for license information.

// SmartSetter Chat (SmartSetter Inc) addition.

// SmartSetter Chat build settings (assets/override/config.json). The app is locked to one
// server, so people never type a server address, and it offers Sign in with Google through our
// plugin's gateway (Google SSO built into Mattermost needs a paid license).

import LocalConfig from '@assets/config.json';
import {sanitizeUrl} from '@utils/url';

type SmartSetterConfig = {
    DefaultServerUrl?: string;
    DefaultServerName?: string;
    LockServerUrl?: boolean;
    SmartSetterGoogleLogin?: boolean;
    SmartSetterGoogleLoginPath?: string;
    SmartSetterGoogleExchangePath?: string;
};

const config = LocalConfig as unknown as SmartSetterConfig;

export const lockedServerUrl = config.DefaultServerUrl || '';
export const lockedServerName = config.DefaultServerName || 'SmartSetter Chat';

// True when the build only talks to DefaultServerUrl (no server screen, no "Add a server").
export const isServerLocked = Boolean(config.LockServerUrl && lockedServerUrl);

export function isLockedServerUrl(url?: string) {
    if (!isServerLocked || !url) {
        return false;
    }
    return sanitizeUrl(url).replace(/\/+$/, '') === sanitizeUrl(lockedServerUrl).replace(/\/+$/, '');
}

export const smartSetterGoogleLogin = Boolean(config.SmartSetterGoogleLogin);

export function smartSetterGoogleLoginUrl(serverUrl: string) {
    return serverUrl.replace(/\/+$/, '') + (config.SmartSetterGoogleLoginPath || '/plugins/io.smartsetter.chat/google/login?mobile=1');
}

// Relative to the server URL (the API client adds it), like every other client route.
export const smartSetterGoogleExchangePath = config.SmartSetterGoogleExchangePath || '/plugins/io.smartsetter.chat/google/mobile/exchange';
