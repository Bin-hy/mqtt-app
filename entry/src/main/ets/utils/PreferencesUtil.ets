import dataPreferences from '@ohos.data.preferences';
import common from '@ohos.app.ability.common';

const PREFERENCES_NAME = 'mqtt_config';

export class PreferencesUtil {
  private static instance: PreferencesUtil;
  private preferences: dataPreferences.Preferences | null = null;

  private constructor() {}

  public static getInstance(): PreferencesUtil {
    if (!PreferencesUtil.instance) {
      PreferencesUtil.instance = new PreferencesUtil();
    }
    return PreferencesUtil.instance;
  }

  public async init(context: common.UIAbilityContext) {
    this.preferences = await dataPreferences.getPreferences(context, PREFERENCES_NAME);
  }

  public async saveConfig(key: string, value: string | number | boolean) {
    if (this.preferences) {
      await this.preferences.put(key, value);
      await this.preferences.flush();
    }
  }

  public async getConfig(key: string, defaultValue: string | number | boolean): Promise<string | number | boolean> {
    if (this.preferences) {
      return await this.preferences.get(key, defaultValue) as string | number | boolean;
    }
    return defaultValue;
  }
}
