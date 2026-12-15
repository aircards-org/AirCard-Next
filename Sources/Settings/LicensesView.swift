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
        .navigationTitle("开源许可")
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
                "AirCard Next 是一个自由开源软件项目，采用 GNU 通用公共许可证第三版（GPL-3.0）发布。你可以在遵守许可证条款的前提下使用、研究、修改和再发布本项目。"
            )
        }
    }

    private var attributionSection: some View {
        licenseSection("功能设计署名") {
            paragraph(
                "AirCard Next 的功能设计基于 Facet 项目（huami1314/Facet）。感谢原作者及所有贡献者在功能探索、交互设计和实现思路方面所做的工作。"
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
        licenseSection("上游项目致谢") {
            paragraph(
                "感谢以下上游项目及其开发者、维护者和社区贡献者提供的开源成果、技术探索与实现参考。"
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
                "各上游项目的著作权归原作者及相应权利人所有。其代码、资源和其他材料的使用与分发须遵守各自的许可证及版权声明。此处致谢不代表上游项目对 AirCard Next 的认可或背书。"
            )
        }
    }

    private var sourceSection: some View {
        licenseSection("获取源代码") {
            paragraph(
                "请前往 AirCard Next 项目仓库的 Releases（发行版本）页面，找到与你当前安装版本对应的 Release，下载随该版本提供的源码包。"
            )

            paragraph(
                "源码包包含对应版本的项目源代码。有关构建环境、依赖项和编译方法，请参阅源码包中的 README、构建文档及相关配置文件。"
            )

            paragraph(
                "你可以在本应用的「设置」→「关于」中查看当前版本号和构建号，以便选择对应的发行版本。"
            )
        }
    }

    private var licenseSummarySection: some View {
        licenseSection("GPL-3.0 许可摘要") {
            licensePoint(
                title: "自由使用",
                description: "你可以为任何目的运行本软件，包括个人、学习、研究和商业用途。"
            )

            licensePoint(
                title: "研究与修改",
                description: "你可以获取、阅读和修改源代码，并根据自己的需要制作修改版本。仅供自己使用的修改通常无需公开发布。"
            )

            licensePoint(
                title: "复制与再分发",
                description: "你可以在遵守 GPL-3.0 条款的前提下复制和再分发本软件，包括原始版本和修改版本，也可以收取费用。"
            )

            licensePoint(
                title: "提供对应源代码",
                description: "分发受 GPL-3.0 约束的目标代码或可执行版本时，须按照许可证规定的方式向接收者提供完整的对应源代码，或采用许可证允许的其他提供方式。"
            )

            licensePoint(
                title: "保留许可与版权声明",
                description: "再分发时须按许可证要求保留适用的版权、许可及免责声明，并向接收者提供 GPL-3.0 许可证副本。分发修改版本时，还须按要求明确标注修改内容及相关日期。"
            )

            licensePoint(
                title: "相同许可与权利保障",
                description: "分发基于本项目形成且受 GPL-3.0 约束的修改作品时，须依照 GPL-3.0 的要求许可整个受约束作品，不得对接收者行使许可证所授予的权利施加额外限制。"
            )

            licensePoint(
                title: "安装信息",
                description: "在许可证规定的特定用户产品分发情形下，还须提供安装和运行修改版本所必需的安装信息。"
            )

            licensePoint(
                title: "无担保声明",
                description: "在适用法律允许的范围内，本软件按现状提供，不提供任何明示或默示的担保，包括但不限于适销性及特定用途适用性的担保。责任限制以许可证及适用法律为准。"
            )
        }
    }

    private var licenseNoticeSection: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.sm12) {
            Text("完整许可条款")
                .font(.headline)
                .foregroundStyle(Tokens.textPrimary)
                .accessibilityAddTraits(.isHeader)

            paragraph(
                "本页面仅用于介绍开源许可及相关致谢，不构成法律意见，也不替代完整的许可证文本。准确、完整且具有约束力的许可条款以项目仓库中的 LICENSE 文件为准。"
            )

            if let url = URL(
                string: "https://www.gnu.org/licenses/gpl-3.0.html"
            ) {
                Link(destination: url) {
                    HStack(spacing: Tokens.Spacing.xs8) {
                        Text("查看 GNU GPL-3.0 官方全文")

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
