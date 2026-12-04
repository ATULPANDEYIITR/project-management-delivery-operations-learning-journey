import java.time.Instant;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.Deque;
import java.util.EnumMap;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.function.Predicate;
import java.util.stream.Collectors;

/**
 * Enterprise Change Impact Analysis.
 *
 * Java 17 implementation with immutable domain records,
 * dependency validation, policy-based risk evaluation,
 * impact assessment, and controlled state transitions.
 */
public class ChangeImpactEnterprise {

    enum ChangeType {
        CODE,
        DATABASE,
        API,
        INFRASTRUCTURE,
        SECURITY,
        CONFIGURATION
    }

    enum Criticality {
        LOW,
        MEDIUM,
        HIGH,
        CRITICAL
    }

    enum ImpactLevel {
        LOW,
        MEDIUM,
        HIGH,
        CRITICAL
    }

    enum ChangeStatus {
        SUBMITTED,
        ANALYZING,
        ANALYZED,
        REJECTED,
        COMPLETED
    }

    record Component(
        String id,
        String name,
        Criticality criticality,
        String owner,
        Set<String> dependencies,
        double recoveryHours
    ) {
        Component {
            if (id == null || id.isBlank()) {
                throw new IllegalArgumentException(
                    "Component ID is required"
                );
            }

            if (name == null || name.isBlank()) {
                throw new IllegalArgumentException(
                    "Component name is required"
                );
            }

            if (owner == null || owner.isBlank()) {
                throw new IllegalArgumentException(
                    "Component owner is required"
                );
            }

            Objects.requireNonNull(criticality);
            dependencies = Set.copyOf(dependencies);

            if (!Double.isFinite(recoveryHours) ||
                recoveryHours < 0) {
                throw new IllegalArgumentException(
                    "Invalid recovery time"
                );
            }
        }
    }

    record ChangeRequest(
        String id,
        String description,
        ChangeType type,
        Set<String> changedComponents,
        int severity,
        double probability,
        boolean breaking
    ) {
        ChangeRequest {
            if (id == null || id.isBlank()) {
                throw new IllegalArgumentException(
                    "Change ID is required"
                );
            }

            if (description == null || description.isBlank()) {
                throw new IllegalArgumentException(
                    "Description is required"
                );
            }

            Objects.requireNonNull(type);
            changedComponents = Set.copyOf(changedComponents);

            if (changedComponents.isEmpty()) {
                throw new IllegalArgumentException(
                    "At least one changed component is required"
                );
            }

            if (severity < 1 || severity > 10) {
                throw new IllegalArgumentException(
                    "Severity must be between 1 and 10"
                );
            }

            if (!Double.isFinite(probability) ||
                probability < 0 || probability > 1) {
                throw new IllegalArgumentException(
                    "Probability must be between 0 and 1"
                );
            }
        }
    }

    record ImpactAssessment(
        String componentId,
        String componentName,
        String owner,
        int dependencyDistance,
        double riskScore,
        ImpactLevel impactLevel,
        List<String> reasons
    ) {
        ImpactAssessment {
            reasons = List.copyOf(reasons);
        }
    }

    record AnalysisReport(
        String analysisId,
        String changeId,
        Instant analyzedAt,
        List<ImpactAssessment> assessments,
        int criticalCount,
        int highCount
    ) {
        AnalysisReport {
            assessments = List.copyOf(assessments);
        }
    }

    record AnalysisPolicy(
        Map<Criticality, Double> criticalityWeights,
        double sensitiveChangeFactor,
        double breakingChangeFactor
    ) {
        AnalysisPolicy {
            criticalityWeights = Map.copyOf(criticalityWeights);

            if (sensitiveChangeFactor < 1 ||
                breakingChangeFactor < 1) {
                throw new IllegalArgumentException(
                    "Risk multipliers must be at least 1"
                );
            }

            for (Criticality criticality : Criticality.values()) {
                if (!criticalityWeights.containsKey(criticality)) {
                    throw new IllegalArgumentException(
                        "Missing criticality weight: " + criticality
                    );
                }

                double weight = criticalityWeights.get(criticality);

                if (!Double.isFinite(weight) || weight <= 0) {
                    throw new IllegalArgumentException(
                        "Invalid criticality weight"
                    );
                }
            }
        }

        static AnalysisPolicy standard() {
            Map<Criticality, Double> weights =
                new EnumMap<>(Criticality.class);

            weights.put(Criticality.LOW, 1.0);
            weights.put(Criticality.MEDIUM, 1.5);
            weights.put(Criticality.HIGH, 2.0);
            weights.put(Criticality.CRITICAL, 3.0);

            return new AnalysisPolicy(weights, 1.2, 1.25);
        }
    }

    static class DependencyGraph {
        private final Map<String, Component> components =
            new LinkedHashMap<>();

        private final Map<String, Set<String>> reverse =
            new HashMap<>();

        void add(Component component) {
            Objects.requireNonNull(component);

            if (components.putIfAbsent(
                component.id(), component
            ) != null) {
                throw new IllegalArgumentException(
                    "Duplicate component: " + component.id()
                );
            }
        }

        void build() {
            reverse.clear();

            for (Component component : components.values()) {
                for (String dependency : component.dependencies()) {
                    if (!components.containsKey(dependency)) {
                        throw new IllegalArgumentException(
                            "Unknown dependency: " + dependency
                        );
                    }

                    reverse.computeIfAbsent(
                        dependency,
                        key -> new HashSet<>()
                    ).add(component.id());
                }
            }

            validateCycles();
        }

        private void validateCycles() {
            Set<String> visited = new HashSet<>();
            Set<String> active = new HashSet<>();

            for (String id : components.keySet()) {
                visit(id, visited, active);
            }
        }

        private void visit(
            String id,
            Set<String> visited,
            Set<String> active
        ) {
            if (active.contains(id)) {
                throw new IllegalArgumentException(
                    "Circular dependency detected at " + id
                );
            }

            if (visited.contains(id)) return;

            active.add(id);

            for (String dependency :
                components.get(id).dependencies()) {
                visit(dependency, visited, active);
            }

            active.remove(id);
            visited.add(id);
        }

        Component get(String id) {
            Component component = components.get(id);

            if (component == null) {
                throw new IllegalArgumentException(
                    "Unknown component: " + id
                );
            }

            return component;
        }

        Map<String, Integer> affectedComponents(
            Set<String> changed
        ) {
            Map<String, Integer> distances =
                new LinkedHashMap<>();

            Deque<String> queue = new ArrayDeque<>();

            for (String id : changed) {
                get(id);
                distances.put(id, 0);
                queue.addLast(id);
            }

            while (!queue.isEmpty()) {
                String current = queue.removeFirst();
                int nextDistance = distances.get(current) + 1;

                for (String dependent :
                    reverse.getOrDefault(current, Set.of())) {
                    if (!distances.containsKey(dependent)) {
                        distances.put(dependent, nextDistance);
                        queue.addLast(dependent);
                    }
                }
            }

            return distances;
        }
    }

    interface RiskEvaluator {
        ImpactAssessment evaluate(
            ChangeRequest change,
            Component component,
            int distance
        );
    }

    static class PolicyRiskEvaluator implements RiskEvaluator {
        private final AnalysisPolicy policy;

        PolicyRiskEvaluator(AnalysisPolicy policy) {
            this.policy = policy;
        }

        @Override
        public ImpactAssessment evaluate(
            ChangeRequest change,
            Component component,
            int distance
        ) {
            double categoryFactor =
                switch (change.type()) {
                    case DATABASE, SECURITY ->
                        policy.sensitiveChangeFactor();
                    default -> 1.0;
                };

            double breakingFactor =
                change.breaking()
                    ? policy.breakingChangeFactor()
                    : 1.0;

            double proximity = 1.0 / (1 + distance);

            double score = Math.min(
                100,
                change.severity()
                    * 10
                    * change.probability()
                    * policy.criticalityWeights().get(
                        component.criticality()
                    )
                    * categoryFactor
                    * breakingFactor
                    * proximity
            );

            ImpactLevel level =
                score >= 70 ? ImpactLevel.CRITICAL :
                score >= 45 ? ImpactLevel.HIGH :
                score >= 25 ? ImpactLevel.MEDIUM :
                ImpactLevel.LOW;

            List<String> reasons = new ArrayList<>();

            reasons.add(
                distance == 0
                    ? "Directly modified component"
                    : "Indirect dependency at distance " + distance
            );

            if (component.criticality() == Criticality.HIGH ||
                component.criticality() == Criticality.CRITICAL) {
                reasons.add("High business criticality");
            }

            if (change.breaking()) {
                reasons.add("Breaking change");
            }

            if (categoryFactor > 1) {
                reasons.add("Sensitive change category");
            }

            return new ImpactAssessment(
                component.id(),
                component.name(),
                component.owner(),
                distance,
                Math.round(score * 100.0) / 100.0,
                level,
                reasons
            );
        }
    }

    static class ChangeRegistry {
        private final Map<String, ChangeStatus> states =
            new HashMap<>();

        private static final Map<ChangeStatus, Set<ChangeStatus>>
            TRANSITIONS = Map.of(
                ChangeStatus.SUBMITTED,
                Set.of(
                    ChangeStatus.ANALYZING,
                    ChangeStatus.REJECTED
                ),
                ChangeStatus.ANALYZING,
                Set.of(
                    ChangeStatus.ANALYZED,
                    ChangeStatus.REJECTED
                ),
                ChangeStatus.ANALYZED,
                Set.of(
                    ChangeStatus.COMPLETED,
                    ChangeStatus.REJECTED
                ),
                ChangeStatus.REJECTED,
                Set.of(),
                ChangeStatus.COMPLETED,
                Set.of()
            );

        void register(ChangeRequest change) {
            if (states.putIfAbsent(
                change.id(), ChangeStatus.SUBMITTED
            ) != null) {
                throw new IllegalArgumentException(
                    "Duplicate change ID: " + change.id()
                );
            }
        }

        void transition(
            String changeId,
            ChangeStatus next
        ) {
            ChangeStatus current = states.get(changeId);

            if (current == null) {
                throw new IllegalArgumentException(
                    "Unknown change: " + changeId
                );
            }

            if (!TRANSITIONS.get(current).contains(next)) {
                throw new IllegalStateException(
                    "Invalid transition: " + current + " -> " + next
                );
            }

            states.put(changeId, next);
        }

        ChangeStatus get(String changeId) {
            return states.get(changeId);
        }
    }

    static class ImpactAnalysisService {
        private final DependencyGraph graph;
        private final RiskEvaluator evaluator;
        private final ChangeRegistry registry;
        private final Map<String, AnalysisReport> reports =
            new HashMap<>();

        ImpactAnalysisService(
            DependencyGraph graph,
            RiskEvaluator evaluator,
            ChangeRegistry registry
        ) {
            this.graph = graph;
            this.evaluator = evaluator;
            this.registry = registry;
        }

        AnalysisReport analyze(ChangeRequest change) {
            registry.register(change);

            try {
                registry.transition(
                    change.id(), ChangeStatus.ANALYZING
                );

                Map<String, Integer> affected =
                    graph.affectedComponents(
                        change.changedComponents()
                    );

                List<ImpactAssessment> assessments =
                    affected.entrySet()
                        .stream()
                        .map(entry -> evaluator.evaluate(
                            change,
                            graph.get(entry.getKey()),
                            entry.getValue()
                        ))
                        .sorted(
                            Comparator.comparingDouble(
                                ImpactAssessment::riskScore
                            ).reversed().thenComparing(
                                ImpactAssessment::componentId
                            )
                        )
                        .collect(Collectors.toList());

                int criticalCount = (int) assessments.stream()
                    .filter(a -> a.impactLevel() ==
                        ImpactLevel.CRITICAL)
                    .count();

                int highCount = (int) assessments.stream()
                    .filter(a -> a.impactLevel() ==
                        ImpactLevel.HIGH)
                    .count();

                AnalysisReport report = new AnalysisReport(
                    UUID.randomUUID().toString(),
                    change.id(),
                    Instant.now(),
                    assessments,
                    criticalCount,
                    highCount
                );

                reports.put(change.id(), report);

                registry.transition(
                    change.id(), ChangeStatus.ANALYZED
                );

                return report;

            } catch (RuntimeException exception) {
                if (registry.get(change.id()) ==
                    ChangeStatus.ANALYZING) {
                    registry.transition(
                        change.id(), ChangeStatus.REJECTED
                    );
                }

                throw exception;
            }
        }

        AnalysisReport getReport(String changeId) {
            return reports.get(changeId);
        }
    }

    private static DependencyGraph createGraph() {
        DependencyGraph graph = new DependencyGraph();

        graph.add(new Component(
            "database",
            "Customer Database",
            Criticality.CRITICAL,
            "Database Team",
            Set.of(),
            8
        ));

        graph.add(new Component(
            "auth",
            "Authentication Service",
            Criticality.CRITICAL,
            "Security Team",
            Set.of("database"),
            6
        ));

        graph.add(new Component(
            "api",
            "Customer API",
            Criticality.HIGH,
            "Backend Team",
            Set.of("auth", "database"),
            4
        ));

        graph.add(new Component(
            "billing",
            "Billing Service",
            Criticality.HIGH,
            "Finance Technology",
            Set.of("api"),
            5
        ));

        graph.add(new Component(
            "web",
            "Customer Web Application",
            Criticality.MEDIUM,
            "Frontend Team",
            Set.of("api", "auth"),
            2
        ));

        graph.add(new Component(
            "analytics",
            "Analytics Platform",
            Criticality.MEDIUM,
            "Data Team",
            Set.of("database", "billing"),
            3
        ));

        graph.build();
        return graph;
    }

    private static void runTests(
        ImpactAnalysisService service,
        ChangeRegistry registry
    ) {
        ChangeRequest testChange = new ChangeRequest(
            "CHG-TEST-001",
            "Test database change",
            ChangeType.DATABASE,
            Set.of("database"),
            8,
            0.8,
            true
        );

        AnalysisReport report = service.analyze(testChange);

        if (report.assessments().size() != 6) {
            throw new IllegalStateException(
                "Affected component count test failed"
            );
        }

        if (report.assessments().get(0).riskScore() <
            report.assessments().get(
                report.assessments().size() - 1
            ).riskScore()) {
            throw new IllegalStateException(
                "Risk ordering test failed"
            );
        }

        if (registry.get(testChange.id()) != ChangeStatus.ANALYZED) {
            throw new IllegalStateException(
                "State transition test failed"
            );
        }

        try {
            new ChangeRequest(
                "INVALID",
                "Invalid severity",
                ChangeType.CODE,
                Set.of("database"),
                12,
                0.5,
                false
            );
            throw new IllegalStateException(
                "Invalid severity was accepted"
            );
        } catch (IllegalArgumentException expected) {
            // Expected validation failure.
        }

        System.out.println("All Java 17 tests passed.");
    }

    public static void main(String[] args) {
        try {
            DependencyGraph graph = createGraph();
            ChangeRegistry registry = new ChangeRegistry();

            ImpactAnalysisService service =
                new ImpactAnalysisService(
                    graph,
                    new PolicyRiskEvaluator(
                        AnalysisPolicy.standard()
                    ),
                    registry
                );

            runTests(service, registry);

            ChangeRequest change = new ChangeRequest(
                "CHG-2026-301",
                "Breaking modification to customer database schema",
                ChangeType.DATABASE,
                Set.of("database"),
                9,
                0.85,
                true
            );

            AnalysisReport report = service.analyze(change);

            System.out.println("\nENTERPRISE CHANGE IMPACT REPORT");
            System.out.println("================================");
            System.out.println("Change ID: " + report.changeId());
            System.out.println("Analysis ID: " + report.analysisId());
            System.out.println(
                "Affected components: " + report.assessments().size()
            );
            System.out.println(
                "Critical impacts: " + report.criticalCount()
            );
            System.out.println(
                "High impacts: " + report.highCount()
            );

            for (ImpactAssessment assessment :
                report.assessments()) {
                System.out.printf(
                    "%-28s %-10s Risk: %6.2f Distance: %d Owner: %s%n",
                    assessment.componentName(),
                    assessment.impactLevel(),
                    assessment.riskScore(),
                    assessment.dependencyDistance(),
                    assessment.owner()
                );
            }

            registry.transition(
                change.id(), ChangeStatus.COMPLETED
            );

            System.out.println(
                "\nFinal status: " + registry.get(change.id())
            );

        } catch (RuntimeException exception) {
            System.err.println(
                "Enterprise analysis failed: " +
                exception.getMessage()
            );
            System.exit(1);
        }
    }
}
