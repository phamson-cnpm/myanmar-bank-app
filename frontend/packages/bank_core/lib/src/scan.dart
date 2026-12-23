/// The things to do in a face scan, in order: look straight, then what the server asked for.
List<String> scanSteps(List<String> actions) => ['straight', ...actions];
