pipeline {
    agent none
    stages {
        stage("Build docker images"){
            // Every stage below publishes the tag that the agents and servers run, so a branch or pull request that is not
            // merged yet must not get here.
            when { branch 'master' }
            parallel {
                stage("Build linux docker image"){
                    agent { label 'docker-linux' }
                    options {
                        throttle(['RamIntensiveJob-OldLaptop'])
                    }
                    steps {
                        checkout scm
                        // epic_github_token: Secret text, a GitHub token of an account linked to Epic (EpicGames/UnrealEngine access).
                        withDockerRegistry(credentialsId: 'ghcr_credentials', url: 'https://ghcr.io') {
                            sh 'docker build -t jenkins-agent-linux:latest -f linux/Dockerfile linux'
                            sh "docker tag jenkins-agent-linux:latest ghcr.io/ohmv-ir/jenkins-agent-linux:latest"
                            sh "docker push ghcr.io/ohmv-ir/jenkins-agent-linux:latest"

                            sh "docker build -t jenkins-agent-linux-ndind:latest -f ndind/Dockerfile ndind"
                            sh "docker tag jenkins-agent-linux-ndind:latest ghcr.io/ohmv-ir/jenkins-agent-linux-ndind:latest"
                            sh "docker push ghcr.io/ohmv-ir/jenkins-agent-linux-ndind:latest"
                        }
                    }
                    post {
                        always {
                            // Images whose tags moved to the new builds (also those of the other image builds on this daemon).
                            sh 'docker image prune -f'
                            // BuildKit keeps its cache apart from images, so image prune leaves it alone. Every cache record
                            // this build used or created was just used, so this only drops cache of the builds it replaced
                            // (and anything else on this daemon nothing has used for a day).
                            sh 'docker builder prune -a -f --filter until=24h'
                        }
                    }
                }
                stage("Build p4 image"){
                    agent { label 'docker-linux' }
                    steps {
                        checkout scm
                        withDockerRegistry(credentialsId: 'ghcr_credentials', url: 'https://ghcr.io') {
                            sh "docker build -t p4-server:latest -f p4/Dockerfile p4"
                            sh "docker tag p4-server:latest ghcr.io/ohmv-ir/p4-server:latest"
                            sh "docker push ghcr.io/ohmv-ir/p4-server:latest"
                        }
                    }
                }
                stage("Build warp sidecar image"){
                    agent { label 'docker-linux' }
                    steps {
                        checkout scm
                        withDockerRegistry(credentialsId: 'ghcr_credentials', url: 'https://ghcr.io') {
                            sh "docker build -t warp-sidecar:latest -f warp/Dockerfile warp"
                            sh "docker tag warp-sidecar:latest ghcr.io/ohmv-ir/warp-sidecar:latest"
                            sh "docker push ghcr.io/ohmv-ir/warp-sidecar:latest"
                        }
                    }
                }
                stage("Build windows docker image"){
                    agent { label 'docker-windows' }
                    options {
                        throttle(['RamIntensiveJob-OldLaptop'])
                    }
                    steps {
                        checkout scm
                        withDockerRegistry(credentialsId: 'ghcr_credentials', url: 'https://ghcr.io') {
                            bat 'docker build --isolation=process -t jenkins-agent-windows:latest -f windows/Dockerfile windows'
                            bat "docker tag jenkins-agent-windows:latest ghcr.io/ohmv-ir/jenkins-agent-windows:latest"
                            bat "docker push ghcr.io/ohmv-ir/jenkins-agent-windows:latest"
                        }
                    }
                    post {
                        always {
                            // The classic Windows builder's cache is the images themselves, so this also drops the cache of
                            // the builds that were replaced; there is no separate build cache to prune.
                            bat 'docker image prune -f'
                        }
                    }
                }
                stage("Build controller docker image"){
                    agent { label 'docker-linux' }
                    steps {
                        checkout scm
                        withDockerRegistry(credentialsId: 'ghcr_credentials', url: 'https://ghcr.io') {
                            sh "docker build -t jenkins-controller:latest -f controller/Dockerfile controller"
                            sh "docker tag jenkins-controller:latest ghcr.io/ohmv-ir/jenkins-controller:latest"
                            sh "docker push ghcr.io/ohmv-ir/jenkins-controller:latest"
                        }
                    }
                }
                stage("Build backrest image"){
                    agent { label 'docker-linux' }
                    steps {
                        checkout scm
                        withDockerRegistry(credentialsId: 'ghcr_credentials', url: 'https://ghcr.io') {
                            sh "docker build -t backrest:latest -f backrest/Dockerfile backrest"
                            sh "docker tag backrest:latest ghcr.io/ohmv-ir/backrest:latest"
                            sh "docker push ghcr.io/ohmv-ir/backrest:latest"
                        }
                    }
                }
                stage("Build openproject image"){
                    agent { label 'docker-linux' }
                    environment {
                        // Keep in step with TAG in the openproject docker-compose config.
                        OP_TAG = '17-slim'
                    }
                    steps {
                        checkout scm
                        withDockerRegistry(credentialsId: 'ghcr_credentials', url: 'https://ghcr.io') {
                            // --pull so a rebuild picks up upstream 17.x point releases behind the same tag.
                            sh 'docker build --pull --build-arg TAG=$OP_TAG -t openproject:$OP_TAG -f openproject/Dockerfile openproject'
                            sh 'docker tag openproject:$OP_TAG ghcr.io/ohmv-ir/openproject:$OP_TAG'
                            sh 'docker push ghcr.io/ohmv-ir/openproject:$OP_TAG'
                        }
                    }
                }
            }
        }
    }
}
