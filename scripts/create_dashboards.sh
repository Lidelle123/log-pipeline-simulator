#!/usr/bin/env bash
set -euo pipefail

OSD_URL="${OSD_URL:-http://localhost:5601}"
INDEX_PATTERN_ID="${INDEX_PATTERN_ID:-app-logs-pattern}"
DASHBOARD_ID="${DASHBOARD_ID:-app-logs-overview}"

api() {
  local method="$1"
  local path="$2"
  local body="${3:-}"

  if [[ -n "$body" ]]; then
    curl -sS -X "$method" "$OSD_URL$path" \
      -H 'osd-xsrf: true' \
      -H 'Content-Type: application/json' \
      --data-binary "$body"
  else
    curl -sS -X "$method" "$OSD_URL$path" \
      -H 'osd-xsrf: true' \
      -H 'Content-Type: application/json'
  fi
}

# 1) Index pattern
index_pattern_payload=$(jq -cn '{attributes:{title:"app-logs-*",timeFieldName:"@timestamp"}}')
api POST "/api/saved_objects/index-pattern/${INDEX_PATTERN_ID}?overwrite=true" "$index_pattern_payload" >/dev/null

echo "✓ Index pattern created: ${INDEX_PATTERN_ID}"

create_vis() {
  local vis_id="$1"
  local title="$2"
  local query="$3"
  local vis_json="$4"

  local vis_state
  vis_state=$(jq -c . <<<"$vis_json")

  local search_source
  search_source=$(jq -cn --arg q "$query" '{
    indexRefName: "kibanaSavedObjectMeta.searchSourceJSON.index",
    query: { language: "kuery", query: $q },
    filter: []
  }')

  local payload
  payload=$(jq -cn \
    --arg title "$title" \
    --arg visState "$vis_state" \
    --arg searchSource "$search_source" \
    --arg indexId "$INDEX_PATTERN_ID" \
    '{
      attributes: {
        title: $title,
        visState: $visState,
        uiStateJSON: "{}",
        description: "",
        version: 1,
        kibanaSavedObjectMeta: {
          searchSourceJSON: $searchSource
        }
      },
      references: [
        {
          name: "kibanaSavedObjectMeta.searchSourceJSON.index",
          type: "index-pattern",
          id: $indexId
        }
      ]
    }')

  api POST "/api/saved_objects/visualization/${vis_id}?overwrite=true" "$payload" >/dev/null
  echo "✓ Visualization created: ${title} (${vis_id})"
}

# 2) HTTP status code breakdown (Pie)
create_vis \
  "vis-http-status-pie" \
  "HTTP status code breakdown" \
  "" \
  '{
    "title": "HTTP status code breakdown",
    "type": "pie",
    "aggs": [
      {"id":"1","enabled":true,"type":"count","schema":"metric","params":{}},
      {"id":"2","enabled":true,"type":"terms","schema":"segment","params":{"field":"status_code","size":10,"order":"desc","orderBy":"1"}}
    ],
    "params": {"addTooltip": true, "addLegend": true, "legendPosition": "right", "isDonut": false}
  }'

# 3) Error rate over time (Line)
create_vis \
  "vis-error-rate-line" \
  "Error rate over time" \
  "level : \"ERROR\"" \
  '{
    "title": "Error rate over time",
    "type": "line",
    "aggs": [
      {"id":"1","enabled":true,"type":"count","schema":"metric","params":{}},
      {"id":"2","enabled":true,"type":"date_histogram","schema":"segment","params":{"field":"@timestamp","interval":"auto","min_doc_count":1,"extended_bounds":{}}}
    ],
    "params": {"addTooltip": true, "addLegend": true, "legendPosition": "right", "smoothLines": false}
  }'

# 4) Top services by request volume (Bar)
create_vis \
  "vis-top-services-bar" \
  "Top services by request volume" \
  "" \
  '{
    "title": "Top services by request volume",
    "type": "histogram",
    "aggs": [
      {"id":"1","enabled":true,"type":"count","schema":"metric","params":{}},
      {"id":"2","enabled":true,"type":"terms","schema":"segment","params":{"field":"service.keyword","size":10,"order":"desc","orderBy":"1"}}
    ],
    "params": {"addTooltip": true, "addLegend": false, "legendPosition": "right"}
  }'

# 5) Response time distribution (Histogram)
create_vis \
  "vis-response-time-hist" \
  "Response time distribution" \
  "" \
  '{
    "title": "Response time distribution",
    "type": "histogram",
    "aggs": [
      {"id":"1","enabled":true,"type":"count","schema":"metric","params":{}},
      {"id":"2","enabled":true,"type":"histogram","schema":"segment","params":{"field":"response_time_ms","interval":50,"min_doc_count":1,"extended_bounds":{}}}
    ],
    "params": {"addTooltip": true, "addLegend": false, "legendPosition": "right"}
  }'

# 6) Auth failure heatmap (Heat map)
create_vis \
  "vis-auth-heatmap" \
  "Auth failure heatmap" \
  "log_type : \"auth\" and level : \"WARN\"" \
  '{
    "title": "Auth failure heatmap",
    "type": "heatmap",
    "aggs": [
      {"id":"1","enabled":true,"type":"count","schema":"metric","params":{}},
      {"id":"2","enabled":true,"type":"date_histogram","schema":"segment","params":{"field":"@timestamp","interval":"auto","min_doc_count":1,"extended_bounds":{}}},
      {"id":"3","enabled":true,"type":"terms","schema":"group","params":{"field":"username.keyword","size":10,"order":"desc","orderBy":"1"}}
    ],
    "params": {"addTooltip": true, "addLegend": true, "legendPosition": "right", "enableHover": false, "colorsNumber": 4, "colorSchema": "Yellow to Red", "setColorRange": false}
  }'

# 7) Alert count by type (Metric)
create_vis \
  "vis-alert-metric" \
  "Alert count by type" \
  "alert : *" \
  '{
    "title": "Alert count by type",
    "type": "metric",
    "aggs": [
      {"id":"1","enabled":true,"type":"count","schema":"metric","params":{}},
      {"id":"2","enabled":true,"type":"terms","schema":"group","params":{"field":"alert.keyword","size":5,"order":"desc","orderBy":"1"}}
    ],
    "params": {"fontSize": 40}
  }'

# 8) Dashboard with all six panels
panels_json=$(jq -cn '[
  {version:"2.11.0",gridData:{x:0,y:0,w:12,h:14,i:"1"},panelIndex:"1",embeddableConfig:{},panelRefName:"panel_0",type:"visualization"},
  {version:"2.11.0",gridData:{x:12,y:0,w:12,h:14,i:"2"},panelIndex:"2",embeddableConfig:{},panelRefName:"panel_1",type:"visualization"},
  {version:"2.11.0",gridData:{x:0,y:14,w:12,h:14,i:"3"},panelIndex:"3",embeddableConfig:{},panelRefName:"panel_2",type:"visualization"},
  {version:"2.11.0",gridData:{x:12,y:14,w:12,h:14,i:"4"},panelIndex:"4",embeddableConfig:{},panelRefName:"panel_3",type:"visualization"},
  {version:"2.11.0",gridData:{x:0,y:28,w:16,h:14,i:"5"},panelIndex:"5",embeddableConfig:{},panelRefName:"panel_4",type:"visualization"},
  {version:"2.11.0",gridData:{x:16,y:28,w:8,h:14,i:"6"},panelIndex:"6",embeddableConfig:{},panelRefName:"panel_5",type:"visualization"}
]')

dashboard_search_source=$(jq -cn '{query:{language:"kuery",query:""},filter:[]}')

dashboard_payload=$(jq -cn \
  --arg title "App Logs Overview" \
  --arg panels "$panels_json" \
  --arg searchSource "$dashboard_search_source" \
  '{
    attributes: {
      title: $title,
      description: "Generated via curl API",
      hits: 0,
      optionsJSON: "{\"useMargins\":true,\"hidePanelTitles\":false}",
      panelsJSON: $panels,
      timeRestore: false,
      version: 1,
      kibanaSavedObjectMeta: {searchSourceJSON: $searchSource}
    },
    references: [
      {name:"panel_0",type:"visualization",id:"vis-http-status-pie"},
      {name:"panel_1",type:"visualization",id:"vis-error-rate-line"},
      {name:"panel_2",type:"visualization",id:"vis-top-services-bar"},
      {name:"panel_3",type:"visualization",id:"vis-response-time-hist"},
      {name:"panel_4",type:"visualization",id:"vis-auth-heatmap"},
      {name:"panel_5",type:"visualization",id:"vis-alert-metric"}
    ]
  }')

api POST "/api/saved_objects/dashboard/${DASHBOARD_ID}?overwrite=true" "$dashboard_payload" >/dev/null

echo "✓ Dashboard created: App Logs Overview (${DASHBOARD_ID})"
echo "Open: ${OSD_URL}/app/dashboards#/view/${DASHBOARD_ID}"
