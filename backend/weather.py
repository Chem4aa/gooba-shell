"""On-demand Open-Meteo forecast with a 15-minute disk cache."""
import json
import time
from urllib.parse import urlencode
from urllib.request import urlopen, Request
from core import atomic_json

def request(host,params):
    with urlopen(Request(host+'?'+urlencode(params),headers={'User-Agent':'GoobaShell/1.0'}),timeout=10) as response:
        return json.loads(response.read(1_000_000))

def forecast(config,path):
    location=config['location'].strip();units=config['units']
    if not location:raise ValueError('Choose your city and country in Settings → Weather.')
    key=[location,units]
    try:cached=json.loads(path.read_text())
    except (OSError,ValueError):cached={}
    if cached.get('key')==key and time.time()-cached.get('fetched',0)<900:return cached
    try:
        places=request('https://geocoding-api.open-meteo.com/v1/search',{'name':location,'count':1,'language':'en'}).get('results',[])
        if not places:raise ValueError('Location not found. Try city, country.')
        place=places[0]
        data=request('https://api.open-meteo.com/v1/forecast',{'latitude':place['latitude'],'longitude':place['longitude'],'current':'temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m','daily':'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max','temperature_unit':units,'timezone':'auto','forecast_days':5})
        if 'current' not in data or 'daily' not in data:raise ValueError('Weather service returned an incomplete forecast')
        result=dict(key=key,fetched=time.time(),place=', '.join(filter(None,[place['name'],place.get('admin1'),place.get('country')])),current=data['current'],daily=data['daily'],unit='°F' if units=='fahrenheit' else '°C',stale=False)
        atomic_json(path,result);return result
    except Exception:
        if cached.get('key')==key:return dict(cached,stale=True)
        raise
