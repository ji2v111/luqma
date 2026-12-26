#!/usr/bin/env python3
"""Writes the AltStore source for a release, keeping up to ten earlier versions that can still be downloaded."""
import datetime, json, os, sys, urllib.error, urllib.request
version, repo = sys.argv[1:3]
base = f'https://github.com/{repo}/releases'
try: old = json.load(urllib.request.urlopen(f'{base}/latest/download/apps.json'))['apps'][0]['versions']
except Exception: old = []   # first release
def there(v):
    """False only for a release that was deleted, so the list never offers a dead download."""
    try: urllib.request.urlopen(urllib.request.Request(v['downloadURL'], method='HEAD'))
    except urllib.error.HTTPError as e: return e.code != 404
    except OSError: pass
    return True
new = {'version': version, 'buildVersion': version.split('.')[-1], 'date': datetime.date.today().isoformat(), 'localizedDescription': 'تحسينات وإصلاحات',
       'downloadURL': f'{base}/download/v{version}/Luqma.ipa', 'size': os.path.getsize('Luqma.ipa'), 'minOSVersion': '17.0'}
why = {'NSCameraUsageDescription': 'قراءة الباركود وتصوير الوجبة', 'NSMicrophoneUsageDescription': 'التسجيل بالصوت', 'NSSpeechRecognitionUsageDescription': 'تحويل الكلام إلى نص', 'NSMotionUsageDescription': 'قراءة الخطوات'}
print(json.dumps({'name': 'لقمة', 'identifier': 'app.luqma.source', 'apps': [{
    'name': 'لقمة', 'bundleIdentifier': 'app.luqma.diary', 'developerName': repo.split('/')[0], 'subtitle': 'يوميات الأكل والتمارين',
    'localizedDescription': 'سجّل أكلك وتمارينك وماءك وصيامك. يشتغل بدون إنترنت وبدون حساب.', 'iconURL': f'https://raw.githubusercontent.com/{repo}/main/App/Assets.xcassets/AppIcon.appiconset/icon.png',
    'tintColor': '#0C5B45', 'versions': [new] + [v for v in old if v['version'] != version and there(v)][:10], 'appPermissions': {'entitlements': [], 'privacy': why}}], 'news': []}, ensure_ascii=False, indent=1))
