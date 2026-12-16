import { abilityDelegatorRegistry, Driver, ON } from '@kit.TestKit';
import { describe, expect, it } from '@ohos/hypium';
import { Want } from '@kit.AbilityKit';

const delegator: abilityDelegatorRegistry.AbilityDelegator = abilityDelegatorRegistry.getAbilityDelegator();
const bundleName: string = abilityDelegatorRegistry.getArguments().bundleName;

// The app opens on one of its own screens: the intro wizard on a fresh install, or the unlock screen
// (or the entry list) when a vault is already in the app's data, which a launch shows instead.
export default function shellTest() {
  describe('ShellTest', () => {
    it('startsOnHome', 0, async () => {
      const want: Want = { bundleName: bundleName, abilityName: 'EntryAbility' };
      await delegator.startAbility(want);
      const driver: Driver = Driver.create();
      let shown: boolean = false;
      const pages: string[] = ['page_Intro', 'page_Unlock', 'page_EntryList'];
      for (const page of pages) {
        try {
          await driver.waitForComponent(ON.id(page), 4000);
          shown = true;
          break;
        } catch (e) {
          shown = false;
        }
      }
      expect(shown).assertTrue();
    })
  })
}
