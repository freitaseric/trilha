const platform = navigator.userAgentData?.platform ?? navigator.platform;

export const isMac = /mac|iphone|ipad/i.test(platform);

document.documentElement.toggleAttribute("data-mac", isMac);
