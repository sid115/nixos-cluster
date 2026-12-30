{
  services.harmonia.cache = {
    enable = true;
    settings = {
      bind = "[::]:5000";
      priority = 50;
    };
  };
}
