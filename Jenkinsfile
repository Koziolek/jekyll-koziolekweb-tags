// CI gema jekyll-koziolekweb-tags: zależności -> testy -> build gema (artefakt).
// Wydanie (tag, push, gem push) robi ręcznie ./release.sh, CI niczego nie publikuje.
//
// Job: Pipeline z SCM, repo na Forgejo, Script Path: Jenkinsfile.
// Wymaga: Ruby 3.4.3 (asdf) na kontrolerze (.tool-versions).
pipeline {
  agent any

  options {
    timeout(time: 10, unit: 'MINUTES')
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '10'))
  }

  environment {
    TZ = 'UTC'
  }

  stages {
    stage('Dependencies') {
      steps {
        sh 'bundle config set --local path vendor/bundle'
        sh 'bundle install --jobs 4'
      }
    }

    stage('Test') {
      steps {
        sh 'bundle exec rake test'
      }
    }

    stage('Build gem') {
      steps {
        sh 'mkdir -p pkg && gem build *.gemspec --output pkg/build.gem'
        archiveArtifacts artifacts: 'pkg/*.gem', fingerprint: true
      }
    }
  }

  post {
    cleanup { deleteDir() }
  }
}
