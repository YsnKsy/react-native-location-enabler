import { useEffect, useState } from 'react';
import { Button, StyleSheet, Text, View } from 'react-native';
import {
  PRIORITIES,
  addListener,
  useLocationSettings,
} from 'react-native-location-enabler';

const { HIGH_ACCURACY } = PRIORITIES;

function Status({ enabled }: { enabled: boolean | undefined }) {
  const [label, style] =
    enabled === undefined
      ? ['Undefined', styles.undefined]
      : enabled
        ? ['Enabled', styles.enabled]
        : ['Disabled', styles.disabled];
  return (
    <Text style={styles.status}>
      Location : [ <Text style={style}>{label}</Text> ]
    </Text>
  );
}

export default function App() {
  const [enabled, requestResolution] = useLocationSettings({
    priority: HIGH_ACCURACY,
    alwaysShow: true,
    needBle: true,
  });
  const [lastChoice, setLastChoice] = useState<string>('-');
  const [events, setEvents] = useState(0);

  // Every check and every dialog also emits onChangeLocationSettings.
  useEffect(() => {
    const subscription = addListener(() => setEvents((count) => count + 1));
    return () => subscription.remove();
  }, []);

  const onPress = async () => {
    const accepted = await requestResolution();
    setLastChoice(accepted ? 'accepted' : 'declined');
  };

  return (
    <View style={styles.container}>
      <Status enabled={enabled} />
      {!enabled && (
        <Button
          color="red"
          title="Request Resolution Location Settings"
          onPress={onPress}
        />
      )}
      <Text style={styles.info}>Last dialog: {lastChoice}</Text>
      <Text style={styles.info}>Events received: {events}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    alignItems: 'center',
    flex: 1,
    justifyContent: 'center',
  },
  status: {
    fontSize: 20,
    margin: 20,
  },
  info: {
    marginTop: 12,
  },
  enabled: {
    color: '#03b503',
  },
  disabled: {
    color: '#b90707',
  },
  undefined: {
    color: '#0000f7',
  },
});
