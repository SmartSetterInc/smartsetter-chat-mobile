// Copyright (c) 2015-present Mattermost, Inc. All Rights Reserved.
// See LICENSE.txt for license information.

// SmartSetter Chat (SmartSetter Inc) addition.

// SmartSetter Chat: shown instead of the server form. The app connects to its one server by
// itself; people only see this for a moment, or with a retry button when the connection fails.

import React from 'react';
import {Image, Text, View} from 'react-native';

import Button from '@components/button';
import Loading from '@components/loading';
import {changeOpacity, makeStyleSheetFromTheme} from '@utils/theme';
import {typography} from '@utils/typography';

type Props = {
    connecting: boolean;
    error?: string;
    onRetry: () => void;
    serverName: string;
    theme: Theme;
};

const getStyles = makeStyleSheetFromTheme((theme: Theme) => ({
    container: {
        flex: 1,
        alignItems: 'center',
        justifyContent: 'center',
        paddingHorizontal: 32,
    },
    logo: {
        width: 72,
        height: 72,
        borderRadius: 16,
        marginBottom: 24,
    },
    title: {
        color: theme.centerChannelColor,
        textAlign: 'center',
        marginBottom: 16,
        ...typography('Heading', 600, 'SemiBold'),
    },
    error: {
        color: changeOpacity(theme.centerChannelColor, 0.72),
        textAlign: 'center',
        marginBottom: 24,
        ...typography('Body', 200, 'Regular'),
    },
}));

const LockedServer = ({connecting, error, onRetry, serverName, theme}: Props) => {
    const styles = getStyles(theme);
    return (
        <View
            style={styles.container}
            testID='server.locked'
        >
            <Image
                source={require('@assets/images/logo.png')}
                style={styles.logo}
            />
            <Text style={styles.title}>{serverName}</Text>
            {Boolean(error) && !connecting &&
            <>
                <Text
                    style={styles.error}
                    testID='server.locked.error'
                >
                    {error}
                </Text>
                <Button
                    onPress={onRetry}
                    size='lg'
                    text='Try again'
                    theme={theme}
                    testID='server.locked.retry'
                />
            </>
            }
            {(connecting || !error) &&
            <Loading
                color={theme.buttonBg}
                size='large'
            />
            }
        </View>
    );
};

export default LockedServer;
