// Copyright (c) 2015-present Mattermost, Inc. All Rights Reserved.
// See LICENSE.txt for license information.

import LocalConfig from '@assets/config.json';
import {isTablet} from '@utils/helpers';

// SmartSetter Chat: our own push proxy (on the chat server) knows the app by these platform
// ids (config.json PushPlatformAndroid / PushPlatformIos). The official Mattermost apps use
// android_rn / apple_rn, so the push router on the server can tell the two apart.
const config = LocalConfig as typeof LocalConfig & {PushPlatformAndroid?: string; PushPlatformIos?: string};

export default {
    IS_TABLET: isTablet(),
    PUSH_NOTIFY_ANDROID_REACT_NATIVE: config.PushPlatformAndroid || 'android_rn',
    PUSH_NOTIFY_APPLE_REACT_NATIVE: config.PushPlatformIos || 'apple_rn',
};
