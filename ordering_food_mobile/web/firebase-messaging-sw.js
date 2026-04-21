try {
  importScripts('/firebase-app.js');
  importScripts('/firebase-messaging.js');
} catch (e) {
  console.error('FCM SW importScripts failed', e);
}

if (typeof firebase === 'undefined') {
  console.error('FCM SW: firebase is undefined after importScripts');
} else {
  firebase.initializeApp({
    apiKey: 'AIzaSyBmjtIx8HRQhY5UpbDfxUlTdRKFbcwA8v4',
    authDomain: 'fir-demo-project-fc309.firebaseapp.com',
    projectId: 'fir-demo-project-fc309',
    storageBucket: 'fir-demo-project-fc309.firebasestorage.app',
    messagingSenderId: '375729521065',
    appId: '1:375729521065:web:8b2121ffb1884f0f0544b8',
  });

  try {
    firebase.messaging();
  } catch (e) {
    console.error('FCM SW: firebase.messaging() failed', e);
  }
}
