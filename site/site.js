(function () {
  var field = document.getElementById("invite-link");
  var button = document.querySelector(".copy");
  if (field && button) {
    button.hidden = false;
    var copied = function () { button.textContent = "Copied"; };
    var fallback = function () {
      field.focus();
      field.select();
      try { if (document.execCommand("copy")) copied(); } catch (e) {}
    };
    button.addEventListener("click", function () {
      if (navigator.clipboard && window.isSecureContext) {
        navigator.clipboard.writeText(field.value).then(copied, fallback);
      } else {
        fallback();
      }
    });
  }
  var choose = function (system) {
    var links = document.querySelectorAll("[data-system]");
    for (var i = 0; i < links.length; i += 1) {
      if (links[i].getAttribute("data-system") === system) links[i].classList.add("main");
    }
  };
  var ua = navigator.userAgentData;
  var platform = (ua && ua.platform) || navigator.platform || "";
  if (/mac/i.test(platform)) {
    choose("mac-arm64");
  } else if (/win/i.test(platform)) {
    choose("windows-x64");
  } else if (/linux/i.test(platform)) {
    var seen = (navigator.platform || "") + " " + ((ua && ua.architecture) || "") + " " + (navigator.userAgent || "");
    var pick = function (arch) {
      if (/aarch64|arm64|\barm\b/i.test(arch)) {
        choose("linux-arm64");
      } else if (/x86_64|x86|x64|amd64|i[36]86/i.test(arch)) {
        choose("linux-x64");
      }
    };
    if (ua && ua.getHighEntropyValues) {
      ua.getHighEntropyValues(["architecture"]).then(function (v) {
        pick((v && v.architecture) || seen);
      }, function () { pick(seen); });
    } else {
      pick(seen);
    }
  }
})();
