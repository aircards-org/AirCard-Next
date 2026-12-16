import SwiftUI

struct LicensesView: View {
    var body: some View {
        ScrollView {
            VStack(
                alignment: .leading,
                spacing: Tokens.Spacing.section24
            ) {
                projectSection

                HairlineDivider()

                attributionSection

                HairlineDivider()

                acknowledgementsSection

                HairlineDivider()

                sourceSection

                HairlineDivider()

                licenseSummarySection

                HairlineDivider()

                licenseNoticeSection
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Tokens.Spacing.pageHorizontal20)
            .padding(.vertical, Tokens.Spacing.xl24)
        }
        .background(Tokens.bgPrimary)
        .navigationTitle("Open Source Licenses")
        .navigationBarTitleDisplayMode(.inline)
        .textSelection(.enabled)
    }

    private var projectSection: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
            Text("AirCard Next")
                .font(.title2.bold())
                .foregroundStyle(Tokens.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Text("GNU General Public License v3.0")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Tokens.textSecondary)

            paragraph(
                "AirCard Next is a free and open source software project released under the GNU General Public License, version 3 (GPL-3.0). You may use, study, modify, and redistribute this project under the terms of the license."
            )
        }
    }

    private var attributionSection: some View {
        licenseSection("Feature Design Credits") {
            paragraph(
                "The feature design of AirCard Next is based on the Facet project (huami1314/Facet). Thanks to the original author and all contributors for their work exploring features, designing interactions, and developing implementation approaches."
            )

            if let url = URL(string: "https://github.com/huami1314/Facet") {
                Link(destination: url) {
                    HStack(spacing: Tokens.Spacing.xs8) {
                        Image(systemName: "link")
                            .accessibilityHidden(true)

                        Text("huami1314/Facet")

                        Image(systemName: "arrow.up.right")
                            .font(.caption)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(Tokens.interactive)
                }
            }
        }
    }

    private var acknowledgementsSection: some View {
        licenseSection("Upstream Project Acknowledgments") {
            paragraph(
                "Thanks to the following upstream projects and their developers, maintainers, and community contributors for their open source work, technical research, and reference implementations."
            )

            VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
                ForEach(
                    ["hotd0g", "blobswap", "NeoSpring", "AirBeep", "Nugget"],
                    id: \.self
                ) { project in
                    HStack(
                        alignment: .firstTextBaseline,
                        spacing: Tokens.Spacing.xs8
                    ) {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Tokens.textTertiary)
                            .accessibilityHidden(true)

                        Text(project)
                            .font(.body.weight(.medium))
                            .foregroundStyle(Tokens.textPrimary)
                    }
                }
            }
            .padding(.vertical, Tokens.Spacing.xxs4)

            paragraph(
                "Copyright for each upstream project belongs to its original authors and respective rights holders. Use and distribution of their code, resources, and other materials are subject to their respective licenses and copyright notices. These acknowledgments do not imply approval or endorsement of AirCard Next by the upstream projects."
            )
        }
    }

    private var sourceSection: some View {
        licenseSection("Get the Source Code") {
            paragraph(
                "Go to the Releases page in the AirCard Next repository, find the release that matches your installed version, and download the source code archive provided with that release."
            )

            paragraph(
                "The archive contains the project source code for that version. For details about the build environment, dependencies, and compilation instructions, see the README, build documentation, and relevant configuration files in the archive."
            )

            paragraph(
                "To find the matching release, check your current version and build number in Settings > About in the app."
            )
        }
    }

    private var licenseSummarySection: some View {
        licenseSection("GPL-3.0 License Summary") {
            licensePoint(
                title: "Freedom to Use",
                description: "You may run this software for any purpose, including personal, educational, research, and commercial use."
            )

            licensePoint(
                title: "Study and Modification",
                description: "You may obtain, read, and modify the source code and create modified versions to suit your needs. You generally don't need to publish modifications made solely for your own use."
            )

            licensePoint(
                title: "Copying and Redistribution",
                description: "You may copy and redistribute original or modified versions of this software under the terms of GPL-3.0. You may also charge a fee."
            )

            licensePoint(
                title: "Providing Corresponding Source Code",
                description: "When distributing object code or executable versions covered by GPL-3.0, you must provide recipients with the complete corresponding source code in the manner specified by the license or make it available by another method the license permits."
            )

            licensePoint(
                title: "Preserving License and Copyright Notices",
                description: "When redistributing the software, you must retain applicable copyright notices, license notices, and disclaimers as required by the license and provide recipients with a copy of GPL-3.0. When distributing modified versions, you must also clearly identify the changes and relevant dates as required."
            )

            licensePoint(
                title: "Same License and Protection of Rights",
                description: "When distributing a modified work based on this project and covered by GPL-3.0, you must license the entire covered work under GPL-3.0 as required. You may not impose additional restrictions on recipients' exercise of the rights granted by the license."
            )

            licensePoint(
                title: "Installation Information",
                description: "In certain cases involving the distribution of User Products, as specified by the license, you must also provide the installation information needed to install and run modified versions."
            )

            licensePoint(
                title: "Disclaimer of Warranty",
                description: "To the extent permitted by applicable law, this software is provided as is, without any express or implied warranties, including but not limited to warranties of merchantability and fitness for a particular purpose. Limitations of liability are governed by the license and applicable law."
            )
        }
    }

    private var licenseNoticeSection: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
            Text("Full License Terms")
                .font(.headline)
                .foregroundStyle(Tokens.textPrimary)
                .accessibilityAddTraits(.isHeader)

            paragraph(
                "This page provides an overview of the open source license and related acknowledgments. It does not constitute legal advice or replace the full license text. For the definitive, complete, and binding license terms, see the LICENSE file in the project repository."
            )

            if let url = URL(
                string: "https://www.gnu.org/licenses/gpl-3.0.html"
            ) {
                Link(destination: url) {
                    HStack(spacing: Tokens.Spacing.xs8) {
                        Text("View the Full Official GNU GPL-3.0 License")

                        Image(systemName: "arrow.up.right")
                            .font(.caption)
                            .accessibilityHidden(true)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Tokens.interactive)
                }
            }
        }
        .padding(.bottom, Tokens.Spacing.xl24)
    }

    private func licenseSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Tokens.textPrimary)
                .accessibilityAddTraits(.isHeader)

            content()
        }
    }

    private func licensePoint(
        title: String,
        description: String
    ) -> some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.xxs4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Tokens.textPrimary)

            paragraph(description)
        }
        .padding(.vertical, Tokens.Spacing.xxs4)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Tokens.textSecondary)
            .lineSpacing(Tokens.Spacing.xxs4)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
