/// Supported component visibility states across the SALADOVA platform
enum VisibilityState {
  show,
  hide,
  enable,
  disable,
  adminOnly;

  static VisibilityState fromString(String? value) {
    switch (value?.toUpperCase()) {
      case 'HIDE':
        return VisibilityState.hide;
      case 'ENABLE':
        return VisibilityState.enable;
      case 'DISABLE':
        return VisibilityState.disable;
      case 'ADMIN_ONLY':
        return VisibilityState.adminOnly;
      case 'SHOW':
      default:
        return VisibilityState.show;
    }
  }
}
