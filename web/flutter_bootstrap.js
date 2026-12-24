{{flutter_js}}
{{flutter_build_config}}

// One thread for the WASM renderer: with several, the scene effects now and
// then crash it at the start and the page stays blank.
_flutter.loader.load({
  config: { forceSingleThreadedSkwasm: true },
});
