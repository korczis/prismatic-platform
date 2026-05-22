import re

with open('templates/concepts/list.html', 'r') as f:
    content = f.read()

# We know the start of the block is {% set concept_families
start_idx = content.find('{% set concept_families = [')
end_idx = content.find('{% endfor %}') + 12

if start_idx != -1 and end_idx != -1:
    # Just remove the whole thing for now, or replace it with a simple list.
    # Actually, we can parse it and generate the HTML!
    families = [
        {"id": "cognitive_systems_family", "title": "Cognitive Systems", "description": "Core AI and reasoning systems that enable investigation intelligence", "color": "amber", "icon": "lightning"},
        {"id": "intelligence_analysis_family", "title": "Intelligence Analysis", "description": "Pattern detection, network analysis, and anomaly discovery", "color": "blue", "icon": "chart-bar"},
        {"id": "technology_stack_family", "title": "Technology Stack", "description": "Underlying systems, databases, and operational infrastructure", "color": "slate", "icon": "cog"},
        {"id": "workflows_family", "title": "Workflows & Processes", "description": "Investigation processes and operational discipline", "color": "teal", "icon": "arrows-right-left"},
        {"id": "applications_family", "title": "Applications & Domains", "description": "Domain-specific operational deployments", "color": "emerald", "icon": "building-library"},
        {"id": "capabilities_family", "title": "Core Capabilities", "description": "Essential platform features and operational modes", "color": "purple", "icon": "rocket-launch"}
    ]
    
    template = """
                    <!-- Family Card -->
                    <div class="bg-gray-800 rounded-2xl border border-gray-700 overflow-hidden shadow-lg hover:shadow-xl hover:border-{color}-600/50 transition-all"
                        x-data="{{ shown: false }}" x-init="setTimeout(() => shown = true, 100)" x-cloak
                        x-show="shown"
                        x-transition:enter="transition ease-out duration-500"
                        x-transition:enter-start="opacity-0 transform -translate-y-4"
                        x-transition:enter-end="opacity-100 transform translate-y-0">

                        <!-- Family Header -->
                        <div class="p-6 sm:p-8 border-b border-gray-700 bg-gray-800/50 backdrop-blur-sm">
                            <div class="flex items-start gap-4">
                                <div class="w-14 h-14 rounded-xl flex items-center justify-center bg-{color}-900/30 border border-{color}-700/50 flex-shrink-0">
                                    <svg aria-hidden="true" class="w-7 h-7 text-{color}-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
                                    </svg>
                                </div>
                                <div class="flex-grow min-w-0">
                                    <h2 class="text-xl sm:text-2xl font-black text-white mb-2">{title}</h2>
                                    <p class="text-sm sm:text-base text-gray-400">{description}</p>
                                </div>
                            </div>
                        </div>

                        <!-- Concepts in Family (placeholder for PHASE 3) -->
                        <div class="p-6 sm:p-8 space-y-3">
                            <div class="text-sm text-gray-400">
                                <span class="font-semibold text-gray-300">Concepts in this family:</span>
                                <p class="mt-2 text-gray-500">(Population from JSON entity data in PHASE 3)</p>
                            </div>
                            <div class="pt-2">
                                <a href="#{id}"
                                    class="inline-flex items-center gap-2 px-4 py-2 text-sm font-semibold text-white bg-{color}-600 hover:bg-{color}-700 rounded-lg transition-colors">
                                    View Family
                                    <svg aria-hidden="true" class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                                        <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7l5 5m0 0l-5 5m5-5H6" />
                                    </svg>
                                </a>
                            </div>
                        </div>
                    </div>
"""
    
    html_out = ""
    for f in families:
        html_out += template.format(**f)
        
    new_content = content[:start_idx] + html_out + content[end_idx:]
    with open('templates/concepts/list.html', 'w') as out:
        out.write(new_content)
    print("Fixed concepts/list.html")
