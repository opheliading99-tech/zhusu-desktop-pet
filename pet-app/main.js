const { app, BrowserWindow, ipcMain, shell, screen } = require('electron');
const path = require('path');

app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required');

let win = null;

function createWindow() {
  const wa = screen.getPrimaryDisplay().workArea;
  const W = 500, H = 600;
  win = new BrowserWindow({
    width: W,
    height: H,
    x: wa.x + wa.width - W - 12,
    y: wa.y + wa.height - H - 12,
    transparent: true,
    frame: false,
    alwaysOnTop: true,
    resizable: false,
    hasShadow: false,
    fullscreenable: false,
    webPreferences: {
      preload: path.join(__dirname, 'preload.js')
    }
  });
  win.setAlwaysOnTop(true, 'screen-saver');
  win.loadURL('http://127.0.0.1:8898/?pet=1');
}

app.whenReady().then(() => {
  createWindow();
  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => app.quit());

ipcMain.on('win-close', () => { if (win) win.close(); });
ipcMain.on('open-full', () => { shell.openExternal('http://127.0.0.1:8898'); });
ipcMain.on('peek', (e, peeked) => {
  if (!win) return;
  const wa = screen.getPrimaryDisplay().workArea;
  const W = 500, H = 600;
  if (peeked) {
    win.setBounds({ x: wa.x + wa.width - 96, y: wa.y + wa.height - 126, width: 88, height: 118 });
  } else {
    win.setBounds({ x: wa.x + wa.width - W - 12, y: wa.y + wa.height - H - 12, width: W, height: H });
  }
});
