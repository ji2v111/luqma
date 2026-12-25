#!/usr/bin/env python3
"""Writes the AltStore source for a release, keeping the ten versions before it."""
import datetime, json, os, sys, urllib.request
version, repo = sys.argv[1:3]
base = f'https://github.com/{repo}/releases'
try: old = json.load(urllib.request.urlopen(f'{base}/latest/download/apps.json'))['apps'][0]['versions']
except Exception: old = []   # first release
new = {'version': version, 'buildVersion': version.split('.')[-1], 'date': datetime.date.today().isoformat(), 'localizedDescription': 'تحسينات وإصلاحات',
       'downloadURL': f'{base}/download/v{version}/Luqma.ipa', 'size': os.path.getsize('Luqma.ipa'), 'minOSVersion': '17.0'}
why = {'NSCameraUsageDescription': 'قراءة الباركود وتصوير الوجبة', 'NSMicrophoneUsageDescription': 'التسجيل بالصوت', 'NSSpeechRecognitionUsageDescription': 'تحويل الكلام إلى نص', 'NSMotionUsageDescription': 'قراءة الخطوات'}
print(json.dumps({'name': 'لقمة', 'identifier': 'app.luqma.source', 'apps': [{
    'name': 'لقمة', 'bundleIdentifier': 'app.luqma.diary', 'developerName': repo.split('/')[0], 'subtitle': 'يوميات الأكل والتمارين',
    'localizedDescription': 'سجّل أكلك وتمارينك وماءك وصيامك. يشتغل بدون إنترنت وبدون حساب.', 'iconURL': f'https://raw.githubusercontent.com/{repo}/main/App/Assets.xcassets/AppIcon.appiconset/icon.png',
    'tintColor': '#0C5B45', 'versions': [new] + [v for v in old if v['version'] != version][:10], 'appPermissions': {'entitlements': [], 'privacy': why}}], 'news': []}, ensure_ascii=False, indent=1))
