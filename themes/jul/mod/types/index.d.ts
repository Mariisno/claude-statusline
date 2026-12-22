export type IsOn = boolean

declare module 'claude-code' {
  interface PluginState {
    jul: { isOn: IsOn }
  }
}
