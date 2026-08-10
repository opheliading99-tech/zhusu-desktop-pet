const { ipcRenderer } = require('electron');

window.petWindow = {
  close: () => ipcRenderer.send('win-close'),
  openFull: () => ipcRenderer.send('open-full'),
  peek: (peeked) => ipcRenderer.send('peek', peeked)
};
