# Privacy Policy — Nubilith

**Effective Date:** 30 December 2026  
**Publisher:** CrispVane Labs  
**Support Contact:** support@crispvanelabs.com  
**Public Privacy Page:** https://crispvanelabs.com/nubilith/privacy

## 1. Local-First, Account-Free Design
Nubilith does not require user accounts, does not collect or sell personal information, does not include third-party advertising or analytics SDKs, and does not perform automated decision-making (ADM) profiling under the Australian Privacy Act 1988 (APP 1.7–1.9). CrispVane Labs does not operate a server that receives your location or weather queries.

## 2. Location, Search & Third-Party Weather Processors
- **Current Location (Optional):** If you grant macOS Location Services permission, Nubilith requests coarse city/suburb-level accuracy (`kCLLocationAccuracyKilometer`). Coordinates are rounded to two decimal places (~1 km) before being transmitted to the weather provider, and Apple's geocoder resolves your coarse position into a place label. The last coarse (~1 km) fix is stored locally in sandboxed `UserDefaults` so forecasts and the Dock icon refresh on relaunch.
- **Manual Earth Locations:** Typed suburb/neighbourhood/city and country queries are sent to Open-Meteo's geocoding API (`geocoding-api.open-meteo.com`).
- **Forecast Requests & Network Metadata:** Forecast and air-quality requests transmit rounded (~1 km) coordinates to Open-Meteo (`api.open-meteo.com`, `air-quality-api.open-meteo.com`) or Apple Weather (`WeatherKit.framework`, when entitled). Those third-party services receive standard network metadata (such as your IP address) and process requests under their own terms and privacy policies.
- **Non-Earth Solar System Planets:** Planetary atmospheric reference views use bundled public-domain NASA Planetary Fact Sheet values and transmit zero network requests.

## 3. Local Storage, Retention & Deletion
Saved locations, preferences (appearance mode, refresh cadence, window geometry, shortcut mappings), and offline forecast caches reside inside Nubilith's macOS App Sandbox container. Removing a saved location immediately deletes its local forecast cache file; orphaned cache files are pruned on launch. Note that dragging a sandboxed macOS app to the Trash does not automatically remove `~/Library/Containers/com.crispvanelabs.nubilith/`; deleting that container folder removes all remaining local data.
