import { app, BrowserWindow } from 'electron';

function createWindow() {
  const win = new BrowserWindow({
    hasShadow: false,
    enableLargerThanScreen: true,
    // roundedCorners: false,
    // webPreferences: {
    //   nodeIntegration: true,
    //   contextIsolation: false,
    // },
    backgroundColor: '#242424',
    // thickFrame: false,
  });

  win.webContents.openDevTools({ mode: 'detach' });

  win.loadURL('http://localhost:4200'); // Load your Angular app here

  return win;
}
app.whenReady().then(createWindow);
